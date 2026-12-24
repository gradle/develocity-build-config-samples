# Uncommitted changes

Before any edit, check for uncommitted changes to tracked files (`git status --porcelain --untracked-files=no`): the skill could not tell them from its own edits in a shared file. When there are some, interactive, ask the user to commit or stash them first, or to go on (the skill says what going on means for its commit); non-interactive, stop and say why.
