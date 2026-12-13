#!/usr/bin/env python3
"""Build article inputs and audit pkgdown HTML without executing examples."""
from __future__ import annotations
import argparse, copy, difflib, json, os, re, shutil, subprocess
from collections import Counter
from pathlib import Path
from urllib.parse import unquote, urlsplit, urlunsplit
from lxml import etree, html

SITE_PREFIX = "/flaiR/"
SITE_HOST = "davidycliao.github.io"
FENCE = chr(96) * 3
HISTORICAL = ("Historical example output from an earlier rendering with the same "
              "displayed code. It was not rerun or validated for this development "
              "version, updated data splits, or current dependencies.")

def code_key(code):
    return "\n".join(line.rstrip() for line in code.splitlines() if line.strip())

def serialize(node):
    return etree.tostring(node, encoding="unicode", method="html", with_tail=False)

def serialize_output(node, chunk):
    node = copy.deepcopy(node)
    headings = chunk.xpath("preceding::*[self::h2 or self::h3 or self::h4 or self::h5][1]")
    context = " ".join(headings[0].text_content().split()) if headings else "embedding visualization"
    for image in node.xpath(".//img"):
        if not image.get("alt"):
            image.set("alt", "Historical tutorial figure: " + context + ".")
    return serialize(node)

def output_sibling(node):
    classes = set((node.get("class") or "").split())
    if node.tag == "pre":
        return "sourceCode" not in classes
    if node.tag == "script":
        return node.get("type") == "application/json" and bool(node.get("data-for"))
    if node.tag == "p":
        return bool(node.xpath(".//img")) and not node.text_content().strip()
    return node.tag == "div" and bool(classes & {"html-widget", "figure", "historical-output"})

def old_outputs(path):
    if not path.exists():
        return [], []
    tree = html.parse(str(path))
    safe_baseline = bool(tree.xpath("//div[@class='historical-output']"))
    records = []
    for div in tree.xpath("//div[contains(concat(' ',normalize-space(@class),' '),' sourceCode ')]"):
        codes = div.xpath("./pre/code")
        if not codes:
            continue
        source, output = [], []
        for line in codes[0].text_content().splitlines():
            (output if line.lstrip().startswith("#>") else source).append(line)
        fragments = []
        if output:
            pre = etree.Element("pre")
            etree.SubElement(pre, "code").text = "\n".join(output)
            fragments.append(serialize(pre))
        sibling = div.getnext()
        while (sibling is not None and output_sibling(sibling)
               and (not safe_baseline or "historical-output" in (sibling.get("class") or "").split())):
            if "historical-output" in (sibling.get("class") or "").split():
                fragments.extend(serialize_output(child, div) for child in sibling
                                 if "text-muted" not in (child.get("class") or "").split())
            else:
                fragments.append(serialize_output(sibling, div))
            sibling = sibling.getnext()
        records.append({"key": code_key("\n".join(source)), "html": fragments})
    assets = []
    for node in tree.xpath("//script[@src] | //link[@href]"):
        url = node.get("src") or node.get("href")
        if not urlsplit(url).scheme and "_files/" in url:
            assets.append(serialize(node))
    return records, list(dict.fromkeys(assets))

def split_rmd(text):
    """Treat Rmd as text: never evaluate chunk options or inline R."""
    if text.startswith("---\n"):
        _, front, text = text.split("---", 2)
        match = re.search(r"(?m)^title:\s*(.+?)\s*$", front)
        title = match.group(1).strip("\"'") if match else "Article"
    else:
        title = "Article"
    lines, pieces, current, chunks = text.splitlines(), [], [], []
    index = 0
    while index < len(lines):
        match = re.match(r"^(\x60{3,}|~{3,})\{([A-Za-z][\w.-]*)(.*?)\}\s*$", lines[index])
        if not match:
            current.append(lines[index])
            index += 1
            continue
        pieces.append(("text", "\n".join(current)))
        current = []
        delimiter, engine, options = match.groups()
        if engine.lower() != "r":
            raise ValueError("Unexpected executable engine: " + engine)
        start = index + 1
        index = start
        while index < len(lines) and not re.match(
                "^" + re.escape(delimiter[0]) + "{" + str(len(delimiter)) + r",}\s*$", lines[index]):
            index += 1
        if index == len(lines):
            raise ValueError("Unclosed executable chunk")
        code = "\n".join(lines[start:index])
        chunks.append({"code": code, "key": code_key(code),
                       "include": not re.search(r"\binclude\s*=\s*(FALSE|F)\b", options),
                       "echo": not re.search(r"\becho\s*=\s*(FALSE|F)\b", options)})
        pieces.append(("chunk", len(chunks) - 1))
        index += 1
    pieces.append(("text", "\n".join(current)))
    return title, pieces, chunks

def prepare(source, baseline, stage, report):
    records = {}
    destination = stage / "vignettes"
    destination.mkdir(parents=True, exist_ok=True)
    for path in sorted((source / "vignettes").glob("*.Rmd")):
        title, pieces, chunks = split_rmd(path.read_text())
        previous, assets = old_outputs(baseline / "articles" / (path.stem + ".html"))
        visible = [(i, c) for i, c in enumerate(chunks) if c["include"] and c["echo"]]
        matcher = difflib.SequenceMatcher(a=[r["key"] for r in previous],
                                         b=[c["key"] for _, c in visible], autojunk=False)
        retained = {}
        for match in matcher.get_matching_blocks():
            for offset in range(match.size):
                before = previous[match.a + offset]
                current_index, current = visible[match.b + offset]
                if before["html"] and current["key"] == before["key"]:
                    retained[current_index] = before["html"]
        body = []
        for kind, value in pieces:
            if kind == "text":
                body.append(re.sub(r"(?<!\x60)\x60r[ \t]+([^\x60]+)\x60",
                                   chr(96) + r"\1" + chr(96), value))
                continue
            chunk = chunks[value]
            if not chunk["include"]:
                continue
            if chunk["echo"]:
                body.append(FENCE + "r\n" + chunk["code"] + "\n" + FENCE)
            if value in retained:
                body.append('<div class="historical-output">\n'
                            '<p class="text-muted"><small>' + HISTORICAL + "</small></p>\n"
                            + "\n".join(retained[value]) + "\n</div>")
        if path.stem == "tutorial":
            body.insert(0, '<div class="alert alert-info" role="note">\n'
                "<strong>Documentation build:</strong> No R or Python examples were "
                "executed. Retained predictions, figures, training scores, and performance "
                "tables are historical illustrations, not validation of the updated examples.\n</div>")
        if assets and retained:
            body.insert(0, "\n".join(assets))
        safe = ("---\ntitle: " + json.dumps(title) + "\noutput: rmarkdown::html_vignette\n"
                "vignette: >\n  %\\VignetteIndexEntry{" + title + "}\n"
                "  %\\VignetteEngine{knitr::rmarkdown}\n  %\\VignetteEncoding{UTF-8}\n---\n\n"
                + "\n\n".join(body) + "\n")
        if re.search(r"(?m)^(\x60{3,}|~{3,})\{", safe) or re.search(r"(?<!\x60)\x60r[ \t]+", safe):
            raise ValueError("Executable R survived sanitization: " + str(path))
        (destination / path.name).write_text(safe)
        records[path.name] = {"source_chunks": len(chunks), "visible_chunks": len(visible),
            "old_rendered_chunks": len(previous), "retained_output_chunks": len(retained),
            "retained_images": sum(f.count("<img") for fs in retained.values() for f in fs),
            "discarded_output_chunks": sum(bool(r["html"]) for r in previous) - len(retained)}
    # Copy assets only: no stale HTML, training data, models, or search indexes.
    for relative in ["deps", "articles/tutorial_files", "articles/quickstart_files"]:
        src = baseline / relative
        if src.is_dir():
            shutil.copytree(src, stage / "docs" / relative, dirs_exist_ok=True,
                ignore=shutil.ignore_patterns("*.pt", "*.bin", "*.ckpt", "*.safetensors",
                    "*.onnx", "*.rds", "*.RData", "*.tsv", "*.log", "__pycache__"))
    report.write_text(json.dumps(records, indent=2) + "\n")
    print(json.dumps(records, indent=2))

def resolve_path(root, page, url):
    parsed = urlsplit(url)
    if parsed.scheme or parsed.netloc:
        if parsed.hostname != SITE_HOST or not parsed.path.startswith(SITE_PREFIX):
            return None
        intended = root / unquote(parsed.path[len(SITE_PREFIX):])
    elif not parsed.path:
        intended = page
    elif parsed.path.startswith(SITE_PREFIX):
        intended = root / unquote(parsed.path[len(SITE_PREFIX):])
    elif parsed.path.startswith("/"):
        return ("outside", None, None, parsed)
    else:
        intended = page.parent / unquote(parsed.path)
    intended = Path(os.path.normpath(intended))
    try:
        parts = intended.relative_to(root).parts
    except ValueError:
        return ("outside", intended, None, parsed)
    actual, wrong_case = root, False
    for part in parts:
        names = os.listdir(actual) if actual.is_dir() else []
        if part in names:
            actual = actual / part
        else:
            matches = [n for n in names if n.casefold() == part.casefold()]
            if len(matches) != 1:
                return ("missing", intended, None, parsed)
            actual = actual / matches[0]
            wrong_case = True
    if actual.is_dir():
        if "index.html" not in os.listdir(actual):
            return ("missing", intended / "index.html", None, parsed)
        actual = actual / "index.html"
    return ("case" if wrong_case else "ok", intended, actual, parsed)

def audit_git_index(root):
    """Read the index only when root is the worktree root; never mutate it."""
    root = root.resolve()
    git = shutil.which("git")
    if not git:
        return {"checked": False, "reason": "git-unavailable", "issues": []}
    # Inspect the index belonging to this directory, not a caller's alternate
    # GIT_INDEX_FILE or a repository selected through inherited Git variables.
    environment = {key: value for key, value in os.environ.items()
                   if key not in {"GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE"}}
    command = [git, "-C", str(root)]
    try:
        top = subprocess.run(command + ["rev-parse", "--show-toplevel"],
                             env=environment, capture_output=True, timeout=15)
        if top.returncode or Path(os.fsdecode(top.stdout).strip()).resolve() != root:
            return {"checked": False, "reason": "not-worktree-root", "issues": []}
        index = subprocess.run(command + ["ls-files", "--cached", "-z"],
                               env=environment, capture_output=True, timeout=15, check=True)
    except (OSError, subprocess.SubprocessError) as error:
        return {"checked": False, "reason": "index-read-failed", "issues": [
            {"file": ".git/index", "problem": "git-index-read", "detail": str(error)}]}
    paths = sorted({os.fsdecode(path) for path in index.stdout.split(b"\0") if path})
    issues, folded, directory_entries = [], {}, {}
    for relative in paths:
        folded.setdefault(relative.casefold(), []).append(relative)
        actual, status = root, "ok"
        for component in Path(relative).parts:
            if actual not in directory_entries:
                directory_entries[actual] = os.listdir(actual) if actual.is_dir() else []
            names = directory_entries[actual]
            if component in names:
                actual = actual / component
                continue
            matches = [name for name in names if name.casefold() == component.casefold()]
            if len(matches) != 1:
                status = "missing"
                break
            status = "case"
            actual = actual / matches[0]
        if status != "ok":
            issues.append({"file": relative, "problem": "git-index-" + status,
                           "actual": str(actual.relative_to(root)) if status == "case" else None})
    for group in folded.values():
        if len(group) > 1:
            issues.append({"file": ".git/index", "problem": "git-index-casefold-duplicate",
                           "paths": group})
    return {"checked": True, "paths": len(paths), "issues": issues}

def audit(root):
    root = root.resolve()
    issues, counts, ids = [], Counter(), {}
    pages = sorted(root.rglob("*.html"))
    for page in pages:
        tree = html.parse(str(page))
        ids[page] = set(tree.xpath("//@id | //a/@name"))
    for page in pages:
        tree = html.parse(str(page))
        for node in tree.xpath("//*[@href or @src]"):
            for attribute in ("href", "src"):
                url = node.get(attribute)
                if not url or url.startswith(("data:", "javascript:", "mailto:", "tel:")):
                    continue
                result = resolve_path(root, page, url)
                if result is None:
                    continue
                status, _, actual, parsed = result
                counts["local_links"] += 1
                if status == "ok" and parsed.fragment and actual.suffix.lower() == ".html":
                    if unquote(parsed.fragment) not in ids.get(actual, set()):
                        status = "anchor"
                if status != "ok":
                    counts[status] += 1
                    issues.append({"file": str(page.relative_to(root)), "line": node.sourceline,
                        "attribute": attribute, "url": url, "problem": status,
                        "actual": str(actual.relative_to(root)) if actual else None})
    # Redirect URLs must not appear as searchable function documentation.
    search_file = root / "search.json"
    if search_file.exists():
        search = json.loads(search_file.read_text())
        for page in pages:
            tree = html.parse(str(page))
            if tree.xpath("//meta[translate(@http-equiv,'REFSH','refsh')='refresh']"):
                relative = page.relative_to(root).as_posix()
                for row in search:
                    if isinstance(row, dict) and isinstance(row.get("path"), str):
                        if urlsplit(row["path"]).path.endswith("/" + relative):
                            issues.append({"file": "search.json", "problem": "indexed-redirect",
                                           "url": row["path"]})
    redirect_manifest = root / "required-redirects.json"
    if redirect_manifest.exists():
        redirects = json.loads(redirect_manifest.read_text())
        counts["configured_redirects"] = len(redirects)
        for old, new in redirects:
            for url in (old, new):
                result = resolve_path(root, root / "index.html", url)
                status, _, actual, parsed = result
                if status == "ok" and parsed.fragment and unquote(parsed.fragment) not in ids.get(actual, set()):
                    status = "anchor"
                if status != "ok":
                    issues.append({"file": "required-redirects.json", "url": url,
                                   "problem": "redirect-" + status})
    git_index = audit_git_index(root)
    issues.extend(git_index.pop("issues"))
    if git_index["checked"]:
        counts["git_index_paths"] = git_index["paths"]
    return {"html_pages": len(pages), "counts": dict(counts),
            "git_index": git_index, "issues": issues}

def normalize(root):
    root = root.resolve()
    # Keep the historical filename spelling on case-sensitive hosting.
    for old, new in [
        ("reference/flaiR.html", "reference/flair.html"),
        ("reference/flair_data.Sentence.html", "reference/flair_data.sentence.html"),
        ("reference/flair_models.Sequencetagger.html", "reference/flair_models.sequencetagger.html")]:
        src, dst = root / old, root / new
        if src.exists() and src.name != dst.name:
            temporary = src.with_name(src.name + ".case-tmp")
            src.rename(temporary)
            temporary.rename(dst)
    rewrites = []
    for page in sorted(root.rglob("*.html")):
        tree = html.parse(str(page))
        changed = False
        for node in tree.xpath("//*[@href or @src]"):
            # pkgdown 2.2's absolute-link transform adds a bogus /NA source to
            # inline analytics scripts on 404.html. Keep the inline GA code.
            if (node.tag == "script" and (node.text or "").strip()
                    and node.get("src") == "https://" + SITE_HOST + SITE_PREFIX + "NA"):
                del node.attrib["src"]
                rewrites.append({"file": str(page.relative_to(root)),
                                 "before": SITE_PREFIX + "NA", "after": "inline script"})
                changed = True
            for attribute in ("href", "src"):
                url = node.get(attribute)
                result = resolve_path(root, page, url) if url else None
                if result is None or result[0] != "case":
                    continue
                _, _, actual, parsed = result
                newpath = (SITE_PREFIX + actual.relative_to(root).as_posix()
                           if parsed.scheme or parsed.netloc or parsed.path.startswith(SITE_PREFIX)
                           else Path(os.path.relpath(actual, page.parent)).as_posix())
                corrected = urlunsplit(parsed._replace(path=newpath))
                node.set(attribute, corrected)
                rewrites.append({"file": str(page.relative_to(root)),
                                 "before": url, "after": corrected})
                changed = True
        for node in tree.xpath("//link[@rel='icon'][@type]"):
            mime = node.get("type")
            corrected = mime.strip(chr(0x201c) + chr(0x201d) + "\"'")
            if corrected != mime:
                node.set("type", corrected)
                changed = True
        if changed:
            tree.write(str(page), encoding="utf-8", method="html", doctype="<!DOCTYPE html>")
    return rewrites

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    prep = sub.add_parser("prepare")
    for argument in ("source", "baseline", "stage", "report"):
        prep.add_argument("--" + argument, type=Path, required=True)
    for command in ("normalize", "audit"):
        item = sub.add_parser(command)
        item.add_argument("root", type=Path)
        item.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    if args.command == "prepare":
        prepare(args.source, args.baseline, args.stage, args.report)
    elif args.command == "normalize":
        result = normalize(args.root)
        args.report.write_text(json.dumps(result, indent=2) + "\n")
        print("Normalized", len(result), "local link paths")
    else:
        result = audit(args.root)
        args.report.write_text(json.dumps(result, indent=2) + "\n")
        print(json.dumps(result, indent=2))
        raise SystemExit(bool(result["issues"]))

if __name__ == "__main__":
    main()
