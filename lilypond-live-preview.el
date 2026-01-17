;;; lilypond-live-preview.el --- Live preview for LilyPond without external servers -*- lexical-binding: t; -*-
;;
;; Filename: lilypond-live-preview.el
;; Description: Auto-compilation and PDF preview for LilyPond in Emacs
;; Author: Numa Tortolero
;; Created: Sáb Ene 17 2026
;; Version: 1.2
;; Package-Requires: (lilypond-mode pdf-tools)
;; Keywords: lilypond, pdf-tools, music, emacs
;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;;; Commentary:
;; This package provides a seamless live-preview experience for LilyPond.
;; It runs the 'lilypond' executable directly as an asynchronous process.
;;
;; Features:
;; - Automatic compilation on idle (customizable).
;; - Manual compilation via keybinding (C-c l).
;; - Robust PDF refreshing using PDF Tools.
;; - Intelligent window management.
;;
;; Installation:
;; 1. Ensure 'lilypond' is in your PATH.
;; 2. (require 'lilypond-live-preview)
;; 3. (add-hook 'lilypond-mode-hook #'lilypond-live-preview-mode)
;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(require 'lilypond-mode)
(require 'pdf-tools)
(require 'ol)

;; Ensure PDFs open with pdf-tools
(add-to-list 'auto-mode-alist '("\.pdf\'" . pdf-view-mode))

(defgroup lilypond-live-preview nil
  "Live preview for LilyPond."
  :group 'applications)

;;; Custom Variables

(defcustom lilypond-live-preview-auto-compile t
  "If non-nil, enable automatic compilation after idle time.
If nil, compilation must be triggered manually via `lilypond-live-preview-compile-now' (C-c l)."
  :type 'boolean
  :group 'lilypond-live-preview
  :set (lambda (sym val)
         (set-default sym val)
         (when (bound-and-true-p lilypond-live-preview-mode)
           (lilypond-live-preview--reset-timer))))

(defcustom lilypond-live-preview-idle-seconds 1.5
  "Seconds of idleness before triggering a recompilation.
Only used if `lilypond-live-preview-auto-compile' is non-nil."
  :type 'float
  :group 'lilypond-live-preview
  :set (lambda (sym val)
         (set-default sym val)
         (when (bound-and-true-p lilypond-live-preview-mode)
           (lilypond-live-preview--reset-timer))))

(defcustom lilypond-live-preview-command "lilypond"
  "The LilyPond executable command."
  :type 'string
  :group 'lilypond-live-preview)

(defcustom lilypond-live-preview-show-log t
  "If non-nil, show the compilation log buffer."
  :type 'boolean
  :group 'lilypond-live-preview)

;;; Internal Variables

(defvar-local lilypond-live-preview--timer nil
  "Idle timer for live preview compilation.")

(defvar lilypond-live-preview--process-name "lilypond-live"
  "Name of the compilation process.")

(defvar lilypond-live-preview--buffer-name "*lilypond-live*"
  "Name of the compilation log buffer.")

;;; Compilation Logic

(defun lilypond-live-preview--handle-success (log-buffer pdf-file)
  "Handles successful compilation: refreshes PDF and manages windows."
  ;; 1. Scroll log to end
  (when (buffer-live-p log-buffer)
    (with-current-buffer log-buffer
      (goto-char (point-max))
      (let ((win (get-buffer-window log-buffer)))
        (when win (set-window-point win (point-max))))))

  ;; 2. Refresh PDF
  (let ((pdf-buffer (and (file-exists-p pdf-file)
                      (find-file-noselect pdf-file nil t)))) ;; NOWARN=t
    (when pdf-buffer
      (with-current-buffer pdf-buffer
        ;; Ensure we are in pdf-view-mode
        (unless (eq major-mode 'pdf-view-mode)
          (pdf-view-mode))

        ;; Prevent "File changed on disk. Reread?" prompts
        (set-buffer-modified-p nil)

        ;; Prefer pdf-view-revert-buffer if available
        (if (fboundp 'pdf-view-revert-buffer)
          (pdf-view-revert-buffer nil t)
          (revert-buffer nil t t)))

      (message "LilyPond PDF Refreshed: %s" (file-name-nondirectory pdf-file))

      ;; 3. Display PDF intelligently (preserve layout)
      (unless (get-buffer-window pdf-buffer)
        (display-buffer pdf-buffer
          '(display-buffer-in-side-window .
             ((side . right)
               (window-width . 0.5))))))))

(defun lilypond-live-preview--sentinel (process event)
  "Sentinel to handle process completion.
Retrieves PDF path from process properties."
  (unless (process-live-p process)
    (let ((buffer (process-buffer process))
           ;; Retrieve the PDF file path stored in the process object
           (pdf-file (process-get process 'ly-pdf-file)))

      (when (buffer-live-p buffer)
        (with-current-buffer buffer
          (insert (format "\n--- Process %s ---\"" (string-trim event)))))

      (if (zerop (process-exit-status process))
        ;; Success: Wait a bit for FS and refresh
        (run-at-time 1.0 nil
          #'lilypond-live-preview--handle-success
          buffer
          pdf-file)
        ;; Failure
        (message "LilyPond compilation failed. Check log.")))))

(defun lilypond-live-preview--compile (file-path)
  "Run the lilypond process on FILE-PATH."
  ;; Kill previous process if running
  (let ((old-proc (get-process lilypond-live-preview--process-name)))
    (when (process-live-p old-proc)
      (interrupt-process old-proc)
      (accept-process-output old-proc 0.1 nil t)
      (delete-process old-proc)))

  (let* ((pdf-file (concat (file-name-sans-extension file-path) ".pdf"))
          (buffer (get-buffer-create lilypond-live-preview--buffer-name)))

    ;; Setup Log Buffer
    (with-current-buffer buffer
      ;; Optional: Don't erase if you want history, but erasing is cleaner for live preview
      (erase-buffer)
      (insert (format "Compiling %s...\n" file-path)))

    (when lilypond-live-preview-show-log
      (display-buffer buffer
        '(display-buffer-below-selected . ((window-height . 0.3)))))

    ;; Start Process
    (let ((proc (start-process lilypond-live-preview--process-name
                  buffer
                  lilypond-live-preview-command
                  "-dpoint-and-click"
                  file-path)))
      ;; IMPORTANT: Store the PDF filename in the process object
      (process-put proc 'ly-pdf-file pdf-file)

      ;; Use the standard sentinel signature (process event)
      (set-process-sentinel proc #'lilypond-live-preview--sentinel))))

(defun lilypond-live-preview--trigger ()
  "Called by timer to trigger compilation."
  (when (and (buffer-file-name)
          (eq major-mode 'lilypond-mode))
    (when (buffer-modified-p)
      (save-buffer))
    (lilypond-live-preview--compile (buffer-file-name))))

;;; Timer Management

(defun lilypond-live-preview--reset-timer ()
  "Reset the idle timer based on settings."
  ;; Always cancel existing timer first
  (when (timerp lilypond-live-preview--timer)
    (cancel-timer lilypond-live-preview--timer))

  ;; Only start a new timer if:
  ;; 1. Auto-compile is enabled
  ;; 2. We are in a valid buffer (checked by run-with-idle-timer context usually, but good to be safe)
  (when lilypond-live-preview-auto-compile
    (setq lilypond-live-preview--timer
      (run-with-idle-timer
        lilypond-live-preview-idle-seconds
        nil ;; Do not repeat automatically (triggered by post-command-hook)
        #'lilypond-live-preview--trigger))))

;;; Minor Mode

;;;###autoload
(define-minor-mode lilypond-live-preview-mode
  "Toggle live preview for LilyPond files."
  :init-value nil
  :lighter " LyLive"
  :keymap nil
  (if lilypond-live-preview-mode
    (progn
      (message "LilyPond Live Preview enabled.")
      (add-hook 'post-command-hook #'lilypond-live-preview--reset-timer nil t)
      ;; Initial timer setup
      (lilypond-live-preview--reset-timer))
    (progn
      (message "LilyPond Live Preview disabled.")
      (remove-hook 'post-command-hook #'lilypond-live-preview--reset-timer t)
      (when (timerp lilypond-live-preview--timer)
        (cancel-timer lilypond-live-preview--timer)))))

;;; Manual Command
(defun lilypond-live-preview-compile-now ()
  "Force compilation of the current file."
  (interactive)
  (when (buffer-file-name)
    (save-buffer)
    (lilypond-live-preview--compile (buffer-file-name))))

(define-key lilypond-mode-map (kbd "C-c l") 'lilypond-live-preview-compile-now)

(defun lilypond-live-preview-toggle-auto-compile ()
  "Toggle between automatic and manual compilation."
  (interactive)
  (setq lilypond-live-preview-auto-compile (not lilypond-live-preview-auto-compile))
  (when (bound-and-true-p lilypond-live-preview-mode)
    (lilypond-live-preview--reset-timer))
  (message "LilyPond Auto-compile: %s"
           (if lilypond-live-preview-auto-compile "Enabled" "Disabled")))

(defun lilypond-live-preview-toggle-log ()
  "Toggle visibility of the compilation log buffer.
Immediately hides or shows the buffer window if it exists."
  (interactive)
  (setq lilypond-live-preview-show-log (not lilypond-live-preview-show-log))
  
  (let ((buffer (get-buffer lilypond-live-preview--buffer-name)))
    (when buffer
      (if lilypond-live-preview-show-log
          ;; Enable: Show it immediately
          (display-buffer buffer 
            '(display-buffer-below-selected . ((window-height . 0.3))))
        ;; Disable: Hide it immediately if visible
        (let ((win (get-buffer-window buffer)))
          (when win (delete-window win))))))
  
  (message "LilyPond Log Display: %s"
           (if lilypond-live-preview-show-log "Enabled" "Disabled")))

(define-key lilypond-mode-map (kbd "C-c L") 'lilypond-live-preview-toggle-log)

;;; SyncTeX Support
(defun lilypond-live-preview-synctex-handler (path)
  "SyncTeX handler for textedit:// links."
  (interactive)
  (when (string-match ":\([0-9]+\):\([0-9]+\):\([0-9]+\)\'" path)
    (let* ((beg (match-beginning 0))
            (file-path (substring path 0 beg))
            (line (string-to-number (match-string 1 path)))
            (column (string-to-number (match-string 2 path))))
      (when (file-exists-p file-path)
        (find-file-other-window file-path)
        (goto-line line)
        (move-to-column column)
        (recenter)))))

(org-link-set-parameters "textedit" :follow #'lilypond-live-preview-synctex-handler)

;;; PDF Tools Configuration (Silence "Reread from disk?" prompts)
(add-hook 'pdf-view-mode-hook
  #'(lambda ()
      (setq-local auto-revert-verbose nil)
      (auto-revert-mode 1)))

(provide 'lilypond-live-preview)
;;; lilypond-live-preview.el ends here
