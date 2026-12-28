# Diagrams

The overview of the whole flow, the agents and the workflows are Mermaid diagrams
written in the Markdown itself, so GitHub draws them and they change with the text:
the SDLC at the top of the README, the agents in [docs/AGENTS.md](../AGENTS.md) and
the workflows in [docs/WORKFLOWS.md](../WORKFLOWS.md). The README shows the agents
and workflows diagrams too: change both copies.

`architecture` is an Excalidraw drawing. To change it:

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
