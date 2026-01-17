# LilyPond Live Preview for Emacs

**lilypond-live-preview.el** is  a lightweight and  "serverless" Emacs
package  that  provides  real-time  compilation and  PDF  preview  for
[LilyPond](http://lilypond.org/) music scores.

## ✨ Features

*    **Serverless   Architecture:**  No  need  for background daemons.  It just  works with your  standard `lilypond`
executable.
*   **Live Preview:** Automatically compiles your `.ly` file after a short period of inactivity (idle timer).
*   **Smart PDF Refresh:** seamlessly integrates with `pdf-tools` to update the score view instantly without flickering or manual reloading.
*   **Intelligent UI:** 
*   Keeps your code on the left and PDF on the right.
*   Compilation logs appear non-intrusively at the bottom (and can be toggled).
*   Auto-scrolls logs to the latest output.
*   **Robustness:** Handles syntax errors gracefully without breaking the preview loop.
*   **SyncTeX Support:** Basic support for point-and-click navigation.

## 📦 Prerequisites

1.  **Emacs** (27.1 or higher recommended).
2.  **LilyPond**: The `lilypond` executable must be in your system's `PATH`.
3.  **[pdf-tools](https://github.com/vedang/pdf-tools)**: Essential for the high-quality PDF display and auto-refresh capabilities.
4.  **lilypond-mode**: Usually comes with LilyPond or available via MELPA.

## 🚀 Installation

### Manual Installation

1.  Download `lilypond-live-preview.el` and place it in your Emacs load path.
2.  Add the following to your `init.el`:

```elisp
(require 'lilypond-live-preview)
(add-hook 'lilypond-mode-hook #'lilypond-live-preview-mode)
```

### Using `use-package` (Recommended)

```elisp
(use-package lilypond-live-preview
  :ensure t
  :vc (:fetcher github :repo "superguaricho/lilypond-live-preview")
  :after (lilypond-mode pdf-tools)
  :hook (lilypond-mode . lilypond-live-preview-mode)
  :config
  ;; Optional: Customize settings here
  (setq lilypond-live-preview-idle-seconds 1.0))
```

## 🎮 Usage

Open any `.ly` file. The minor mode `LyLive` should be active.

1.  **Start Typing:** Modify your music.
2.  **Wait:** Stop typing for 1.5 seconds (default).
3.  **Watch:** The PDF on the right will update automatically.

### Keybindings

| Keybinding | Command | Description |
| :--- | :--- | :--- |
| `C-c l` | `lilypond-live-preview-compile-now` | Force manual compilation immediately. |
| `C-c L` | `lilypond-live-preview-toggle-log` | Show/Hide the compilation log buffer. |

*Note: You can also bind `M-x lilypond-live-preview-toggle-auto-compile` to a key if you wish to switch between auto and manual modes frequently.*

## ⚙️ Customization

You can customize these variables via `M-x customize-group RET lilypond-live-preview`:

*   **`lilypond-live-preview-auto-compile`**: (`boolean`, default: `t`)
Enable or disable automatic compilation on idle.
*   **`lilypond-live-preview-idle-seconds`**: (`float`, default: `1.5`)
How long to wait before triggering auto-compilation.
*   **`lilypond-live-preview-show-log`**: (`boolean`, default: `t`)
Whether to display the compilation log buffer at the bottom.
*   **`lilypond-live-preview-command`**: (`string`, default: `"lilypond"`)
The command used to run LilyPond. Useful if you have multiple versions or a custom wrapper.

## 🔧 Troubleshooting

**The PDF is not refreshing?**
Ensure you have `pdf-tools` installed and working. This package relies on `pdf-view-revert-buffer` for the best experience.

**I see "File changed on disk. Reread?" prompts.**
This package automatically handles this for you by setting `auto-revert-verbose` to `nil` in `pdf-view-mode`. If you still see them, try restarting the PDF buffer.

**Compilation is slow.**
This package runs a fresh `lilypond` process for every compilation to ensure stability. Speed depends entirely on your LilyPond installation and the complexity of your score.

## 📄 License

GPL-3.0
