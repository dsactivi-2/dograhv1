#!/usr/bin/env python3
import json
import re
import subprocess
from dataclasses import dataclass
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
COMPOSE_PATH = ROOT / "compose.yaml"


@dataclass(frozen=True)
class Source:
    service: str
    repo: str
    tag: str


# Source tags we track. Running this script updates compose.yaml to the *current*
# digest behind each tag, without reformatting the YAML file.
SOURCES: list[Source] = [
    Source("postgres", "pgvector/pgvector", "pg17"),
    Source("redis", "redis", "7"),
    Source("minio", "minio/minio", "latest"),
    Source("cloudflared", "cloudflare/cloudflared", "latest"),
    Source("nginx", "nginx", "alpine"),
    Source("coturn", "coturn/coturn", "latest"),
    # Dograh (default registry is ghcr.io)
    Source("api", "ghcr.io/dograh-hq/dograh-api", "latest"),
    Source("ui", "ghcr.io/dograh-hq/dograh-ui", "latest"),
]


def run(*args: str) -> str:
    return subprocess.check_output(list(args), text=True).strip()


def pull(ref: str) -> None:
    subprocess.check_call(["docker", "pull", ref])


def repo_digest_for(ref: str, repo_prefix: str) -> str:
    raw = run("docker", "image", "inspect", "--format", "{{json .RepoDigests}}", ref)
    digests = json.loads(raw)
    for d in digests:
        if d.startswith(repo_prefix + "@sha256:"):
            return d
    if digests:
        return digests[0]
    raise RuntimeError(f"No RepoDigests found for {ref}")


def replace_service_image(text: str, service: str, new_image: str) -> tuple[str, bool]:
    # Match the 'image:' line inside the top-level 'services:' section for the given service.
    # We rely on docker-compose's common indentation style:
    # services:
    #   <service>:
    #     image: ...
    pattern = re.compile(
        rf"(^[ ]{{2}}{re.escape(service)}:\n(?:^[ ]{{4}}(?!image:).*\n)*?)^[ ]{{4}}image:[^\n]*$",
        re.MULTILINE,
    )

    def _sub(match: re.Match[str]) -> str:
        block = match.group(1)
        return block + f"    image: {new_image}"

    new_text, n = pattern.subn(_sub, text, count=1)
    return new_text, n == 1


def main() -> None:
    if not COMPOSE_PATH.exists():
        raise SystemExit(f"Missing {COMPOSE_PATH}")

    original = COMPOSE_PATH.read_text()
    updated = original

    any_changes = False
    for src in SOURCES:
        tag_ref = f"{src.repo}:{src.tag}"
        pull(tag_ref)
        digest_ref = repo_digest_for(tag_ref, repo_prefix=src.repo)

        updated, replaced = replace_service_image(updated, src.service, digest_ref)
        if not replaced:
            raise SystemExit(
                f"Could not find image line for service '{src.service}' in {COMPOSE_PATH}"
            )

        # Track whether the file content actually changed
        if updated != original:
            any_changes = True

    if not any_changes:
        print("No changes (digests already up to date).")
        return

    COMPOSE_PATH.write_text(updated)
    print(f"Updated digests in {COMPOSE_PATH}")


if __name__ == "__main__":
    main()
