# Diagrams

`how-it-works`, `agents` and `architecture` are Excalidraw drawings. To change one:

1. Open the `.excalidraw` file at [excalidraw.com](https://excalidraw.com)
   (or with the VS Code extension), edit it and save it over the original.
2. Rebuild the animated `.svg` files and commit both:

   ```bash
   cd docs/images/animate && npm install && npx playwright install chromium && npm run build
   ```

Which shape lights up in which step is stored in each element's `customData`,
which Excalidraw keeps when you edit. The format is explained at the top of
[`animate/build.mjs`](animate/build.mjs). A new shape has none and simply stays still.

The animation is SMIL and CSS inside the SVG, because GitHub runs no JavaScript
in images. The whole drawing is always visible, and the motion is switched off
for people who ask their system for reduced motion.
