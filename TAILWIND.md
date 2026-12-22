# Tailwind CSS Setup

This project uses Tailwind CSS 4 through the standalone `@tailwindcss/cli`, run with bun.

```bash
bun install
bun run build:css        # one-off build
bun run build:css:watch  # watch mode, also started by ./bin/dev
```

## Files

- `app/assets/stylesheets/application.css` holds the theme (`@theme` colors and fonts), custom components and utilities
- `app/assets/builds/application.css` is the compiled output and is not committed

Tailwind 4 has no `tailwind.config.js`. Add colors as `--color-*` variables in the `@theme` block and custom classes with `@utility` or `@layer components` in `application.css`. Class names are picked up automatically from the files in the repo.

## Learn More

- [Tailwind CSS Documentation](https://tailwindcss.com/docs)
