# Components

All values come from [../assets/tokens.css](../assets/tokens.css); sizes below are
expressed through tokens or as proportions, so the system can be retuned in one place.

## App shell

- Two columns: a fixed sidebar (`--sidebar-width`) on `--color-background` with a 1px
  right border, and the workspace. Below 768px the sidebar collapses into a horizontal
  navigation bar.
- Brand block: a monogram (the brand's initial in the display serif inside a thin
  outlined arch or circle), the wordmark in the display serif with wide tracking, and a
  tiny tracked tagline.
- Navigation: icon, label, and a muted two-digit index; the active item uses
  `--color-primary-light` with primary text and a hairline border.
- Top bar (`--header-height`): breadcrumb on the left; on the right a short status note,
  the signed-in user's name and role, a circular initials avatar, and a text "Sign out".
- Sidebar foot: a low-opacity botanical line drawing and a two-line serif motto.

## Page heading

Small uppercase label → serif `h1` at `--text-4xl`, regular weight, primary color →
one-sentence subtitle in `--color-text-secondary`. A secondary (outlined) action sits on
the right. An optional context bar (date, filters) follows between two hairlines.

## Headline figures

A row of three to five figures divided by 1px vertical rules, no cards. Each: label,
optional thin icon, the value in the display serif at roughly `--text-4xl` with tabular
numerals, and a one-line note. Show "—" when a value is unavailable, never 0.

## Panel

`--color-surface`, 1px `--color-border`, `--radius-sm`, padding `--space-6`.
Heading: label above a serif `h2`, with a note or control aligned right. End with a
footnote when a figure needs a definition.

## Data table

- Header row: uppercase micro-labels with letter-spacing, `--color-surface-alt`
  background, hairlines above and below.
- Rows: comfortable vertical padding (`--space-4`), a divider under each row, hover tint
  `--color-background`.
- Primary cell text bold with a small second line for identifiers or secondary facts.
- Person cells: circular initials avatar, name, and a secondary line.
- Horizontal scroll container on narrow screens.

## Badges

Pill shape (`--radius-pill`), small text, a dot in `currentColor`, colors from a tone
class on the badge: `.tone-positive`, `.tone-attention`, `.tone-critical`, `.tone-info`,
`.tone-neutral` (read as `var(--tone-fg)` / `var(--tone-bg)`). Map domain values to
tones in one helper function; humanize enum labels and show "Unknown" rather than blank.

## Tiles

Background `--color-background`, 1px border, and a thicker top border in
`var(--tone-fg)`; a small caps meta line, a large serif identifier, a type line, and a
badge. Clicking opens a native `<dialog>` with a definition list and one primary action.

## Charts

Prefer one ring (conic gradient) with the key percentage centered in the serif and a
legend of badges with zero-padded counts. Series colors: primary, botanical, ochre,
terracotta, then border for the remainder.

## Hero panel

`--color-primary-light` background, a botanical drawing bleeding off one edge, a label,
a three-line serif statement with the last line in italic, one factual sentence, and a
text link with an arrow.

## Sign-in card

A centered card (about 400px wide) on the ivory page, a large botanical drawing off one
corner, the brand block, a hairline, a label, a serif greeting, a subtitle, stacked
labeled inputs, an inline error region (`role="alert"`), and a full-width primary button.

## States

| State | Treatment (example copy) |
| --- | --- |
| Loading | Small secondary text inside the panel: "Updating…" |
| Empty | Centered botanical icon, serif line "No records for this view yet", one hint |
| Error | Same layout on `--color-error-bg`: "This section could not be loaded" |
| Forbidden | "You don't have access to this information", plus whom to ask; no substitute data |
