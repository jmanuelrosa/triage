import re
import subprocess
import sys


TAG = re.compile(r"v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)")
BREAKING_HEADER = re.compile(r"^[a-z][a-z-]*(?:\([^\n()]+\))?!:")
BREAKING_FOOTER = re.compile(r"^BREAKING[ -]CHANGE:", re.MULTILINE)
FEATURE_HEADER = re.compile(r"^feat(?:\([^\n()]+\))?:")


def git(*args):
    return subprocess.check_output(("git", *args), text=True, encoding="utf-8", errors="replace")


def next_release(tags):
    versions = {tuple(map(int, match.groups())): match[0] for tag in tags if (match := TAG.fullmatch(tag))}
    if not versions:
        return "v0.1.0", ""

    major, minor, patch = latest = max(versions)
    previous = versions[latest]
    commit = git("rev-parse", "--verify", f"refs/tags/{previous}^{{commit}}").strip()
    if commit not in git("rev-list", "--first-parent", "HEAD").splitlines():
        sys.exit(f"{previous} is not on the first-parent history of this release commit.")
    messages = git("log", "--first-parent", "--format=%B", "-z", f"{commit}..HEAD").strip("\0")
    if not messages:
        sys.exit(f"No new first-parent commits since {previous}.")
    commits = messages.split("\0")

    if any(BREAKING_HEADER.match(message) or BREAKING_FOOTER.search(message) for message in commits):
        major, minor, patch = major + 1, 0, 0
    elif any(FEATURE_HEADER.match(message) for message in commits):
        minor, patch = minor + 1, 0
    else:
        patch += 1
    tag = f"v{major}.{minor}.{patch}"
    if major != 0:
        sys.exit(f"{tag} needs Developer ID signing and notarization; use the local release path.")
    return tag, previous


if __name__ == "__main__":
    tag, previous = next_release(sys.stdin.read().splitlines())
    print(f"tag={tag}\nprevious={previous}")
