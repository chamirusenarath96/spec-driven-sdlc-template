# UX: starter page

One page that shows the app works and is meant to be replaced. There is no
`DESIGN.md` yet (#9), so it uses the default shadcn/ui look.

- **Content:** heading "Your app is running", one sentence "Replace this page in
  `src/app/page.tsx`.", and one button-style link "Read the docs" to the repo's `docs/`.
- **Layout:** one centred column, at most 40rem wide, 1rem side padding. No
  sideways scrolling at 320 px.
- **Colours:** shadcn/ui tokens only. Light and dark follow the device.
- **Accessibility:** one `h1` inside `main`, page language set, visible keyboard
  focus, WCAG 2.2 AA contrast.
- **States:** the page loads no data, so it has no loading or empty state.
  `app/error.tsx` shows "Something went wrong" with a "Try again" button, and
  `app/not-found.tsx` shows "Page not found" with a link home.
