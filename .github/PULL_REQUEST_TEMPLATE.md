## Change summary

Describe what this UiPath change does and why it is required.

## Validation evidence

- [ ] Feature branch CI passed
- [ ] UiPath Studio validation completed locally
- [ ] Relevant test cases / sample transactions executed
- [ ] No secrets, passwords, tokens or production data committed

## Deployment target

Every merged PR is packaged and deployed to the configured Orchestrator PROD folder.

## Reviewer checklist

- [ ] Workflow logic and exception handling reviewed
- [ ] Selectors / paths / queue / asset names reviewed
- [ ] Retry and transaction behaviour reviewed
- [ ] Logs do not expose sensitive data
- [ ] PROD deployment configuration and target folder are correct
