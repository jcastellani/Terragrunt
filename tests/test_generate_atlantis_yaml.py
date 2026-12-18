"""Tests for scripts/generate-atlantis-yaml.py.

Run from the repo root:

    python3 -m unittest discover -s tests
"""
import contextlib
import importlib.util
import io
import os
import sys
import tempfile
import unittest
from unittest import mock

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(REPO_ROOT, "scripts", "generate-atlantis-yaml.py")

# The script's filename has dashes, so it can't be imported by name. Skip writing
# scripts/__pycache__ while loading it.
sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location("generate_atlantis_yaml", SCRIPT)
gen = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(gen)


def write(root, path, content=""):
    full = os.path.join(root, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "w") as f:
        f.write(content)


class FakeRepo(unittest.TestCase):
    """Points the script at a throwaway repo tree built by each test."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = tmp.name
        for name, value in {
            "REPO_ROOT": self.root,
            "CONFIG_DIR": os.path.join(self.root, "config"),
            "OUTPUT": os.path.join(self.root, "atlantis.yaml"),
        }.items():
            patcher = mock.patch.object(gen, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)

    def generate(self):
        with contextlib.redirect_stderr(io.StringIO()):
            gen.main()
        with open(gen.OUTPUT) as f:
            return f.read()


class ModuleDirTest(FakeRepo):
    def test_repo_root_source(self):
        self.assertEqual(
            gen.module_dir("config/dev/aws/us-east-2/acm", "${get_repo_root()}/modules/aws/acm"),
            "modules/aws/acm",
        )

    def test_repo_root_source_is_normalized(self):
        self.assertEqual(
            gen.module_dir("config/x", "${get_repo_root()}/modules/aws/../aws/vpc/"),
            "modules/aws/vpc",
        )

    def test_relative_source(self):
        self.assertEqual(
            gen.module_dir("config/dev/aws/us-east-2/vpc/main", "../../../../../../modules/aws/vpc"),
            "modules/aws/vpc",
        )

    def test_same_directory_relative_source(self):
        self.assertEqual(gen.module_dir("config/dev/unit", "./module"), "config/dev/unit/module")

    def test_remote_sources_are_ignored(self):
        for source in (
            "tfr:///terraform-aws-modules/vpc/aws?version=6.6.0",
            "git::https://github.com/org/repo.git//modules/x?ref=v1",
            "github.com/org/repo//modules/x",
        ):
            with self.subTest(source=source):
                self.assertIsNone(gen.module_dir("config/dev/unit", source))


class SharedConfigFilesTest(FakeRepo):
    def test_collects_config_files_from_nearest_parent_up_to_config(self):
        write(self.root, "config/root.hcl")
        write(self.root, "config/dev/env_config.hcl")
        write(self.root, "config/dev/aws/aws_config.hcl")
        write(self.root, "config/dev/aws/us-east-2/region_config.hcl")
        write(self.root, "config/dev/aws/us-east-2/vpc/terragrunt.hcl")

        self.assertEqual(
            gen.shared_config_files("config/dev/aws/us-east-2/vpc"),
            [
                "config/dev/aws/us-east-2/region_config.hcl",
                "config/dev/aws/aws_config.hcl",
                "config/dev/env_config.hcl",
                "config/root.hcl",
            ],
        )

    def test_ignores_non_shared_files(self):
        write(self.root, "config/root.hcl")
        write(self.root, "config/dev/terragrunt.hcl")  # a parent unit's own config, not shared
        write(self.root, "config/dev/notes_config.txt")
        write(self.root, "config/dev/Cluster_config.hcl")  # uppercase isn't matched
        write(self.root, "config/dev/.terraform.lock.hcl")
        os.makedirs(os.path.join(self.root, "config/dev/unit"))

        self.assertEqual(gen.shared_config_files("config/dev/unit"), ["config/root.hcl"])

    def test_does_not_include_the_units_own_directory(self):
        write(self.root, "config/root.hcl")
        write(self.root, "config/dev/unit/cluster_config.hcl")

        self.assertEqual(gen.shared_config_files("config/dev/unit"), ["config/root.hcl"])

    def test_sorted_within_a_directory(self):
        write(self.root, "config/root.hcl")
        write(self.root, "config/dev/z_config.hcl")
        write(self.root, "config/dev/a_config.hcl")
        os.makedirs(os.path.join(self.root, "config/dev/unit"))

        self.assertEqual(
            gen.shared_config_files("config/dev/unit"),
            ["config/dev/a_config.hcl", "config/dev/z_config.hcl", "config/root.hcl"],
        )


class FindUnitsTest(FakeRepo):
    def test_finds_units_with_a_source_in_sorted_order(self):
        write(self.root, "config/root.hcl")
        write(self.root, "config/dev/b/terragrunt.hcl", 'terraform {\n  source = "../mod-b"\n}\n')
        write(self.root, "config/dev/a/terragrunt.hcl", 'terraform {\n  source = "${get_repo_root()}/modules/a"\n}\n')

        self.assertEqual(
            gen.find_units(),
            [
                ("config/dev/a", "${get_repo_root()}/modules/a"),
                ("config/dev/b", "../mod-b"),
            ],
        )

    def test_skips_terragrunt_files_without_a_source(self):
        # e.g. a parent terragrunt.hcl that only holds includes/locals
        write(self.root, "config/dev/terragrunt.hcl", 'locals {\n  x = 1\n}\n')
        self.assertEqual(gen.find_units(), [])

    def test_skips_excluded_units(self):
        excluded = sorted(gen.EXCLUDED)[0]
        write(self.root, f"{excluded}/terragrunt.hcl", 'terraform {\n  source = "../x"\n}\n')
        self.assertEqual(gen.find_units(), [])

    def test_skips_hidden_directories(self):
        write(
            self.root,
            "config/dev/unit/.terragrunt-cache/abc/terragrunt.hcl",
            'terraform {\n  source = "../x"\n}\n',
        )
        self.assertEqual(gen.find_units(), [])

    def test_source_must_start_a_line(self):
        # a commented-out or embedded "source =" isn't a terraform source
        write(self.root, "config/dev/unit/terragrunt.hcl", '# old: source = "../x"\n')
        self.assertEqual(gen.find_units(), [])


class MainTest(FakeRepo):
    def test_generates_project_entries(self):
        write(self.root, "config/root.hcl")
        write(self.root, "config/dev/env_config.hcl")
        write(self.root, "config/dev/aws/vpc/terragrunt.hcl", 'terraform {\n  source = "../../../../modules/aws/vpc"\n}\n')
        write(self.root, "config/dev/aws/remote/terragrunt.hcl", 'terraform {\n  source = "tfr:///x/y/aws"\n}\n')

        self.assertEqual(
            self.generate(),
            """\
# Generated by scripts/generate-atlantis-yaml.py -- edit that, not this file.
version: 3
automerge: false
parallel_plan: false
parallel_apply: false
projects:
- name: dev/aws/remote
  dir: config/dev/aws/remote
  autoplan:
    enabled: true
    when_modified:
    - "*.hcl"
    - "*.yaml"
    - "../../env_config.hcl"
    - "../../../root.hcl"
- name: dev/aws/vpc
  dir: config/dev/aws/vpc
  autoplan:
    enabled: true
    when_modified:
    - "*.hcl"
    - "*.yaml"
    - "../../../../modules/aws/vpc/**"
    - "../../env_config.hcl"
    - "../../../root.hcl"
""",
        )

    def test_no_units(self):
        os.makedirs(os.path.join(self.root, "config"))
        self.assertTrue(self.generate().endswith("projects:\n"))


class CommittedAtlantisYamlTest(unittest.TestCase):
    """Fails when a unit was added/moved/removed without re-running the generator."""

    def test_atlantis_yaml_is_up_to_date(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = os.path.join(tmp, "atlantis.yaml")
            with mock.patch.object(gen, "OUTPUT", output), contextlib.redirect_stderr(io.StringIO()):
                gen.main()
            with open(output) as f:
                expected = f.read()
        with open(os.path.join(REPO_ROOT, "atlantis.yaml")) as f:
            actual = f.read()
        self.assertEqual(
            actual, expected, "atlantis.yaml is stale: run python3 scripts/generate-atlantis-yaml.py"
        )


if __name__ == "__main__":
    unittest.main()
