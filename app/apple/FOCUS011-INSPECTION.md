# FOCUS011 inspection prerequisite

This separate prerequisite enables the public `WKWebView.isInspectable` facility **only under DEBUG** immediately after view creation. Release retains the SDK default (not inspectable). No viewport, scroll/zoom preference, JavaScript bridge method, CSS, search engine, credential or game-write behavior changes.

The installed public SDK header documents the default as NO and availability from iOS16.4/macOS13.3; the project targets iOS17/macOS14. The existing Debug build configuration defines DEBUG explicitly. No private `developerExtras` setting is used.

## Pin the actual candidate

After source checks and commit, the coordinator rebuilds the Debug target/bundled client and records the exact source commit, binary and bundled asset hashes, simulator device/runtime, and input method. The earlier19:54 simulator binary is not this inspection candidate. Keep the game unconfigured/offline and open the actual manual. Attach the standard Safari Develop/Web Inspector to that simulator app WebView; if it is unavailable, record that prerequisite instead of inferring runtime values from source.

Capture the actual input value before judging search results. Repeat a complete `transfers` query through a genuinely independent reliable path (for example deliberate on-screen typing/paste versus the automation method). A console-driven controlled-input event can additionally separate search filtering from keyboard delivery; label it as programmatic entry rather than a native keyboard test.

## Read-only geometry snapshot

In the attached trusted manual page, this expression only reads the known manual field and layout. It does not call the native bridge or read credentials/cookies/storage:

```js
(() => {
  const input = document.querySelector('.manual-tools input');
  const back = [...document.querySelectorAll('button')]
    .find(button => button.textContent.trim() === 'Return to game');
  const rect = element => {
    if (!element) return null;
    const box = element.getBoundingClientRect();
    return {x: box.x, y: box.y, width: box.width, height: box.height,
      right: box.right, bottom: box.bottom};
  };
  const viewport = window.visualViewport;
  const style = input && getComputedStyle(input);
  return {
    viewportMeta: document.querySelector('meta[name="viewport"]')?.content,
    innerWidth, innerHeight,
    clientWidth: document.documentElement.clientWidth,
    scrollWidth: document.documentElement.scrollWidth,
    visualViewport: viewport && {scale: viewport.scale, width: viewport.width,
      height: viewport.height, offsetLeft: viewport.offsetLeft,
      offsetTop: viewport.offsetTop},
    input: input && {value: input.value, fontSize: style.fontSize,
      fontFamily: style.fontFamily, lineHeight: style.lineHeight,
      focused: document.activeElement === input, bounds: rect(input)},
    back: rect(back),
    manualBounds: rect(document.querySelector('.manual-tools'))
  };
})()
```

Record this at baseline, focus, complete query, keyboard dismissal and return-to-game. Allow the keyboard/viewport to settle before each sample, record timing/input method, and verify whether the complete query and matching manual content are actually present. Retained scale/offset, clipping and inaccessible controls must be distinguished from a lost-character automation event.

Source candidate only: the input inherits its label's0.72rem via `font: inherit`; mobile root styling suggests11.52px. This is not an observed native computed font or confirmed autozoom cause. A scoped input minimum font in `foundation.css` may be considered only after actual metrics/reproduction, preserving the green monospace presentation and intentional user zoom. Do not disable pinch zoom or change the search engine to mask incomplete injected input.

## Validation and remaining gate

Run only the coordinator-approved necessary Debug/Release Mac/iOS host source checks, serially after the current QA slot. Actual inspector attachment, reliable query entry, viewport measurements and any later before/after native correction remain separate observations. No broad backend/session suites or renderer retest are required for this Debug-only inspection switch.

Developer verification: Debug (`-D DEBUG`) and Release (no DEBUG condition) full host sources passed Mac14 and iOS17 Simulator SDK typechecks, serially, with no diagnostics. Source inspection confirms the setter exists only inside the DEBUG guard; the Release path leaves the public SDK default unchanged. This does not yet establish actual Safari Inspector attachment or any native font/viewport/query result. Those observations follow the committed Debug rebuild.
