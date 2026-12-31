# UiPath CI/CD — GitHub Actions

This repository implements the branch and deployment model described below:

- Developers work only on feature / bugfix / hotfix branches.
- All changes go into `main` through a pull request (PR).
- The PR is reviewed and the required validation check must pass before merge.
- **After a PR is merged**, GitHub Actions checks out the exact merge commit, builds the UiPath package, and deploys it to the selected Orchestrator folder.
- The PR must carry exactly one deployment label: `deploy:dev`, `deploy:test`, or `deploy:prod`. The folder is not inferred from the feature branch name.

The repository is configured for the Windows-compatible UiPath project at the repository root, Automation Cloud Orchestrator, UiPath CLI 25.10, and GitHub-hosted Windows runners.

The UiPath project (`project.json`, `Main.xaml`, and supporting files) is already at the repository root. Set `UIPATH_PROJECT_PATH` only if you move it.

## 1. Architecture

```text
UiPath Studio
       |
       | Git commit / push
       v
feature/* | bugfix/* | hotfix/*
       |
       | Push: run CI validation + pack (no Orchestrator credentials)
       v
Open PR to main
       |
       +--> GitHub required review(s)
       |
       +--> PR validation check must pass
       |
       +--> Add exactly one deployment label:
       |      deploy:dev | deploy:test | deploy:prod
       |
       v
Reviewer approves and PR is merged to main
       |
       v
pull_request.closed + merged == true
       |
       v
Checkout exact merge_commit_sha
       |
       v
UiPath CLI 25.10: validate + Workflow Analyzer + pack .nupkg
       |
       +--> Upload .nupkg + SHA-256 manifest (audit / promotion)
       |
       v
Resolve PR deployment label
       |
       +--> deploy:dev  -> Orchestrator DEV folder
       +--> deploy:test -> Orchestrator TEST folder
       +--> deploy:prod -> Orchestrator PROD folder
```

**Important:** no feature-branch push or unmerged PR deploys to Orchestrator. Only a merged PR targeting `main` triggers deployment. The package is built from the merge commit, not from the earlier feature-branch commit.

## 2. Workflows

| Workflow | Trigger | Action | Orchestrator deployment |
|---|---|---|---|
| `UiPath Feature Branch CI` (`ci.yml`) | Push to any non-`main` branch; PR to `main` | Validate project, run UiPath CLI pack (validation + Workflow Analyzer) | Never |
| `UiPath Build and Deploy After Merge` (`deploy-merged-pr.yml`) | PR closed and merged into `main` | Checkout merge commit, resolve target label, validate, pack, upload artifact, deploy | DEV / TEST / PROD selected by PR label |
| `UiPath Promote` (`promote.yml`) | Manual workflow dispatch | Download a previous successful package by run ID, verify SHA-256, deploy to TEST or PROD | Manual promotion / rollback |

The merge workflow is deliberately serialized so two merged PRs do not deploy concurrently. If the target label is missing or if more than one deployment label is present, deployment fails closed.

## 3. Repository structure

```text
.
├── .github/
│   ├── workflows/
│   │   ├── ci.yml
│   │   ├── deploy-merged-pr.yml
│   │   └── promote.yml
│   └── PULL_REQUEST_TEMPLATE.md
├── scripts/
│   ├── Ensure-DotNetDesktopRuntime.ps1
│   ├── Install-UiPathCli.ps1
│   ├── Validate-Project.ps1
│   ├── Pack-Project.ps1
│   ├── Resolve-DeploymentTarget.ps1
│   ├── Verify-BuildArtifact.ps1
│   ├── Test-UiPathAuth.ps1
│   └── Deploy-Package.ps1
├── project.json
├── Main.xaml
├── project.uiproj
└── Framework/ Data/ Tests/ .settings/ .objects/
```

## 4. Pull request and review policy

1. Create a feature branch from `main`, for example `feature/add-invoice-validation` (the CI workflow also runs on any non-`main` branch name).
2. Make changes in UiPath Studio and commit/push to that feature branch.
3. Open a PR with base branch `main`.
4. Wait for `UiPath Feature Branch CI` to pass.
5. Apply exactly one deployment label (`deploy:dev`, `deploy:test`, or `deploy:prod`).
6. A reviewer inspects the workflow and approves the PR.
7. Merge the PR. The post-merge workflow builds from the merge commit and deploys to the labelled folder.

### Configure protection on `main`

Open **Repository → Settings → Branches → Add branch protection rule** (or a ruleset) and target `main`. Configure:

- Require a pull request before merging.
- Require at least **1 approving review** (increase to 2 for Production-sensitive work).
- Dismiss stale approvals when new commits are pushed.
- Require approval of the most recent reviewable push, where available.
- Require status checks to pass; select `Validate and package UiPath project` after the first PR validation run.
- Require conversation resolution before merging.
- Block force pushes and branch deletion.
- Apply rules to administrators / prevent bypass where the plan and repository settings allow it.

Optional: add a `.github/CODEOWNERS` file and enable required Code Owner review so UiPath maintainers must approve workflow changes.

**GitHub Free plan caveat:** branch protection rules and required reviews are available on GitHub Free for public repositories. For **private repositories**, protected branches require GitHub Pro, Team, or Enterprise. If this repository contains proprietary automation code, keep it private and upgrade rather than making it public solely to obtain review gates. Without a plan that supports protected branches on a private repo, GitHub cannot guarantee that a PR approval is required before someone merges.

## 5. Deployment-folder routing

Branch names identify work, not environment. The destination is selected by one PR label:

| Pull request label | GitHub variable | Example Orchestrator folder |
|---|---|---|
| `deploy:dev` | `UIPATH_DEV_FOLDER` | `DEV` |
| `deploy:test` | `UIPATH_TEST_FOLDER` | `TEST` |
| `deploy:prod` | `UIPATH_PROD_FOLDER` | `PROD` |

Create the three labels in **Repository → Issues → Labels**. Set folder variables to the exact Orchestrator folder names or folder paths. Subfolders may use paths supported by UiPath CLI, for example `Shared/Finance/DEV`.

Recommended operating policy:

- Most feature PRs: `deploy:dev`.
- A release candidate that should land in Test: `deploy:test`.
- A reviewed hotfix or approved release: `deploy:prod`.

The workflow intentionally does not assume `main` always means DEV. If your intended rule is that every PR merged to `main` must always deploy to DEV, change the resolver to default to `UIPATH_DEV_FOLDER` and keep TEST/PROD as manual promotion only.

## 6. UiPath CLI / project settings

- Studio: 25.10.
- Project compatibility: Windows.
- Runner: `windows-latest`.
- .NET SDK: 8.x.
- .NET Desktop Runtime: 8.x.
- UiPath CLI: pinned by default to `25.10.6`; override using `UIPATH_CLI_VERSION` after confirming that patch is available and compatible in your environment.

UiPath CLI `package pack` runs project validation and Workflow Analyzer by default. Do not add `--skipValidate` or `--skipAnalyze` in the release workflow unless you deliberately move these checks into an earlier pipeline stage.

## 7. Automation Cloud authentication

Create a **Confidential External Application** in Automation Cloud and use its client credentials in GitHub Actions. Do not use a personal username/password or commit credentials in the repo.

Create GitHub Actions repository secrets:

| Secret | Value |
|---|---|
| `UIPATH_CLIENT_ID` | External Application ID |
| `UIPATH_CLIENT_SECRET` | External Application secret |

Assign the External Application to all three target folders and grant only the Orchestrator permissions required to publish the process package and create/update the process in each target folder. Check the actual folder feed setup and effective role permissions in the tenant before running the pipeline.

UiPath CLI 25.10 uses the following default Orchestrator scopes for External Application authentication when `--applicationScope` is omitted:

```text
OR.Assets OR.BackgroundTasks OR.Execution OR.Folders OR.Robots.Read
OR.Machines.Read OR.Jobs OR.TestSets OR.TestSetExecutions OR.Monitoring OR.Settings.Read
```

If your application's configured scopes differ, align them with the CLI operation. Keep the client secret only in GitHub Secrets and rotate it if exposed.

## 8. GitHub Actions variables

Open **Repository → Settings → Secrets and variables → Actions → Variables** and create:

| Variable | Example | Meaning |
|---|---|---|
| `UIPATH_ORG_NAME` | configured in this repository | Automation Cloud organization/account name for CLI auth |
| `UIPATH_TENANT_NAME` | configured in this repository | Orchestrator tenant name |
| `UIPATH_ORCHESTRATOR_URL` | `https://cloud.uipath.com/` | Orchestrator Cloud URL |
| `UIPATH_DEV_FOLDER` | `DEV` (default) | DEV folder name/path |
| `UIPATH_TEST_FOLDER` | `TEST` (default) | TEST folder name/path |
| `UIPATH_PROD_FOLDER` | `PROD` (default) | PROD folder name/path |
| `UIPATH_PROCESS_NAME` | `AUCP01_Claims` (default) | Process name to create/update |
| `UIPATH_ENTRY_POINT` | `Main.xaml` | Entry point relative to project root |
| `UIPATH_PROJECT_PATH` | `.` (default) | Location of the Studio project |
| `UIPATH_CLI_VERSION` | `25.10.6` | Optional CLI patch override |

`UIPATH_CLIENT_ID` and `UIPATH_CLIENT_SECRET` are **Secrets**, not Variables.

## 9. First-run procedure

1. Keep the complete UiPath project and `project.json` at the repository root, or set `UIPATH_PROJECT_PATH` to its folder.
2. Keep the `UIPATH_ORG_NAME` and `UIPATH_TENANT_NAME` variables and `UIPATH_CLIENT_ID` / `UIPATH_CLIENT_SECRET` secrets configured in GitHub. Set any non-default Orchestrator folder paths as variables.
3. Create the three PR labels.
4. Configure the `main` protection rule / ruleset.
5. Push a feature branch and open a PR to `main`.
6. Confirm the feature branch CI passes. Have a reviewer approve it.
7. Add one target label and merge.
8. Open **Actions → UiPath Build and Deploy After Merge** and confirm the run reports the merge SHA, selected folder, package name and version.
9. Verify the package and process under the selected folder in Orchestrator.

## 10. Artifact promotion and rollback

The merged-PR workflow uploads the `.nupkg` and `artifact-manifest.json` as the `uipath-package` artifact for 30 days. The manifest contains the source commit, package version, run ID and SHA-256. The manual `UiPath Promote` workflow can deploy a package from a prior successful merge run to TEST or PROD and verifies the manifest before deployment. For rollback, use the run ID of the earlier known-good merged build while its artifact is retained.

Promotion workflow inputs:

- `target`: `test` or `production`.
- `build_run_id`: GitHub Actions run ID from the merged-PR deployment workflow.
- `confirm_production`: must be `true` for production promotion.

## 11. What is and is not automated

**Automated:** feature-branch CI, PR validation, UiPath project validation, Workflow Analyzer, package generation after merge, package artifact retention, SHA-256 manifest, folder routing by PR label, OAuth deployment, and manual promotion/rollback.

**Still provisioned/configured by an administrator:** Automation Cloud tenant, Orchestrator folders, External Application registration, folder permissions, Robot runtimes, machine templates, assets, queues, credentials, triggers, and environment-specific settings. A package deployment does not automatically migrate those runtime resources.

## 12. Official documentation

- [UiPath CLI 25.10 compatibility matrix](https://docs.uipath.com/cicd-integrations/standalone/2025.10/user-guide/compatibility-matrix)
- [UiPath CLI 25.10: packing projects](https://docs.uipath.com/cicd-integrations/standalone/2025.10/user-guide/packing-projects-into-a-package)
- [UiPath CLI 25.10: deploying packages](https://docs.uipath.com/cicd-integrations/standalone/2025.10/user-guide/deploying-a-package-to-orchestrator)
- [UiPath: managing Orchestrator processes](https://docs.uipath.com/orchestrator/standalone/2025.10/user-guide/managing-processes)
- [GitHub: protected branches](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches)
- [GitHub: rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets)
