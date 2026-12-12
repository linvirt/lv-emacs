;;; early-init.el --- Emacs early init -*- lexical-binding: t; -*-
;;;
;;; LV-Emacs --- Just my Emacs Configuration
;;;
;;; Commentary:
;; Early initialization file loaded before package system and GUI initialization.
;; Focuses strictly on startup performance, frame defaults, and package archives.

;;; Code:

;; --- Performance & Garbage Collection ---
;; Maximize GC threshold during startup to prevent unnecessary collections
(setq gc-cons-threshold most-positive-fixnum
      gc-cons-percentage 0.6)

;; Temporarily disable file-name-handler-alist during startup for faster loading
(defvar default-file-name-handler-alist file-name-handler-alist)
(setq file-name-handler-alist nil)

;; Restore GC values (16MB) and file-name-handlers once startup completes
(add-hook 'emacs-startup-hook
          (lambda ()
            (setq gc-cons-threshold (* 16 1024 1024)
                  gc-cons-percentage 0.1
                  file-name-handler-alist default-file-name-handler-alist)))

;; --- Package Management & Version Control ---
;; Define package repositories (GNU ELPA, NonGNU ELPA, and MELPA)
(setq package-archives
      '(("gnu"    . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")
        ("melpa"  . "https://melpa.org/packages/")))

;; Restrict version control backends to Git only for faster file opening
(setq vc-handled-backends '(Git))

;; --- Encoding & Language ---
;; Force UTF-8 across the entire Emacs environment and disable default input method
(set-language-environment "UTF-8")
(setq default-input-method nil)

;; --- Frame & GUI Defaults (Prevents Startup Frame Flash) ---
;; Disable UI elements before the initial frame is created
(push '(menu-bar-lines . 0) default-frame-alist)
(push '(tool-bar-lines . 0) default-frame-alist)
(push '(vertical-scroll-bars) default-frame-alist)
(push '(horizontal-scroll-bars) default-frame-alist)

(setq frame-title-format nil                ; Hide or leave window title blank
      frame-resize-pixelwise t              ; Resize frames pixel-by-pixel
      frame-inhibit-implied-resize t        ; Prevent frame resizing on font/UI changes
      inhibit-compacting-font-caches t      ; Keep font caches in memory for smooth rendering
      use-file-dialog nil                   ; Disable GUI file selection dialogs
      use-dialog-box nil)                   ; Disable GUI confirmation pop-up dialogs

;; --- Startup Screen & Initial Buffer ---
(setq inhibit-startup-screen t                        ; Disable default welcome screen
      inhibit-startup-message t                       ; Disable startup message
      inhibit-startup-echo-area-message (user-login-name) ; Suppress echo area message
      initial-buffer-choice nil                       ; Start in the *scratch* buffer
      initial-major-mode 'fundamental-mode            ; Load *scratch* in lightweight mode
      initial-scratch-message nil                     ; Keep *scratch* buffer completely empty
      use-package-verbose nil                         ; Set to t only when debugging startup times
      ad-redefinition-action 'accept)                 ; Suppress advice/redefinition warnings

;; --- Bidirectional Text & Warnings ---
;; Optimize rendering performance by disabling bidirectional text scanning
(setq bidi-display-reordering 'left-to-right
      bidi-paragraph-direction 'left-to-right
      bidi-inhibit-bpa t
      ;; Suppress missing lexical-binding warnings in third-party packages
      warning-suppress-log-types '((files missing-lexbind-cookie)))

(provide 'early-init)
;;; early-init.el ends here
