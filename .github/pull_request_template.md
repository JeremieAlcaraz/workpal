## Summary

- What changed:
- Why:

## Architecture Checklist

- [ ] I changed code in the correct module boundary (`App`, `CommandPalette`, `Search`, `Recipes`, `Engine`, `Input`, `UI`, `Domain`).
- [ ] I avoided introducing circular dependencies between modules.
- [ ] UI files do not contain heavy business logic that belongs to `Search`, `Recipes`, or `Engine`.
- [ ] New recipe step logic (if any) is implemented through a dedicated `StepExecutor`.
- [ ] Recipe format/validation changes (if any) were updated in `RecipeValidator`.
- [ ] The architecture docs were updated if boundaries or contracts changed.

## Testing Checklist

- [ ] `swift build` passes.
- [ ] `swift test` passes.
- [ ] Manual sanity check done for impacted user flows.

## Risk and Rollback

- Risk level (low/medium/high):
- Rollback strategy:
