# Git hooks

After cloning, run this command from the repository root to enable the native
Git hooks:

```shell
cp -rv .hooks/* .git/hooks/
git config --local core.hooksPath .git/hooks
```

This replaces any existing local `core.hooksPath` setting. Sparse checkouts
must include `.hooks`. The hooks require Bash and standard Unix utilities, as
provided by Git for Windows. Repeat the copy command after updating the hooks
to install the new versions.

YAML files are checked with Mike Farah `yq` v4 when available. Otherwise, the
hook uses PowerShell's `ConvertFrom-Yaml` cmdlet (for example, through the
`powershell-yaml` module). On the first YAML validation, the hook detects the
parser and caches the result in the repository-local `yaml.parser` Git setting.
Later runs reuse that value without detection. Supported values are `yq`,
`pwsh`, `pwsh.exe`, `powershell.exe`, and `unavailable`. If neither parser is
available, `unavailable` is cached and YAML validation fails with an explicit
error. After installing or changing a parser, reset the cache to detect again:

```shell
git config --local --unset-all yaml.parser
```

The hook validates staged YAML, fixes trailing whitespace and end-of-file
newlines in the working tree, and rejects local URLs in manifests. Markdown
hard line breaks are preserved. Fixes are not staged automatically; review
and stage them before committing again. Files with unstaged changes are left
untouched.

Checks are split into `.hooks/lib/yaml.bash`, `.hooks/lib/text.bash`, and
`.hooks/lib/local-urls.bash`; `.hooks/pre-commit` coordinates staged files.
