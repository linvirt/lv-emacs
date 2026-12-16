;;; init.el --- Emacs init -*- lexical-binding: t; -*-
;;;
;;; LV-Emacs --- Main Emacs Configuration
;;;
;;; Commentary:
;; Main initialization file for core editor settings, built-in packages,
;; and modular post-init configurations[cite: 6].

;;; Code:

;; ============================================================================
;; 1. Core Editor, File Handling & UI Behavior
;; ============================================================================

;; General UX & Prompts
(setq ring-bell-function 'ignore              ; Disable audible and visual error bells
      use-short-answers t                     ; Allow 'y' or 'n' instead of 'yes' or 'no'
      confirm-nonexistent-file-or-buffer nil) ; Create new files/buffers without confirmation[cite: 6]

;; File Handling, Backups & Auto-Revert
(setq make-backup-files nil                   ; Do not create tilde (~) backup files
      auto-save-default t                     ; Create #auto-save# files
      create-lockfiles t                      ; Create .#lock files for concurrent edit safety
      auto-revert-interval 1                  ; Check for external file changes every 1 second
      require-final-newline t                 ; Automatically add a newline at the end of files
      bookmark-save-flag t)                   ; Save bookmarks immediately upon modification[cite: 6]

;; Window Management & Scrolling
(setq scroll-margin 1                         ; Keep at least 1 line visible above/below cursor
      truncate-lines t                        ; Truncate long lines instead of wrapping them
      indicate-empty-lines nil                ; Do not show fringe indicators for empty lines
      cursor-in-non-selected-windows nil      ; Hide cursor in inactive windows
      highlight-nonselected-windows nil       ; Do not highlight regions in inactive windows
      split-height-threshold nil              ; Prevent automatic horizontal window splits
      split-width-threshold 160               ; Only split vertically if width >= 160 columns
      window-combination-resize t             ; Resize windows proportionally when splitting
      pop-up-windows nil                      ; Prevent automatic new windows for pop-ups
      temp-buffer-max-height 8)               ; Limit max height of temporary buffers to 8 lines[cite: 6]

;; Editing & Text Formatting
(setq indent-tabs-mode nil                    ; Use spaces instead of tabs for indentation
      tab-width 4                             ; Display tab characters as 4 spaces wide
      fill-column 79                          ; Set line-wrap/fill width to 79 characters
      sentence-end-double-space nil           ; Single space after period ends a sentence
      text-mode-ispell-word-completion nil)   ; Disable default Ispell completion in text-mode[cite: 6]

;; Global Minor Modes (UI & Editing)
(column-number-mode 1)                        ; Show column number in the mode-line
(electric-indent-mode 1)                      ; Automatically indent on newline
(global-display-line-numbers-mode -1)         ; Explicitly disable global line numbers[cite: 6]

;; ============================================================================
;; 2. Built-in Packages (via use-package)
;; ============================================================================

;; Replace selected text when typing
(use-package delsel
  :ensure nil
  :hook (after-init . delete-selection-mode))[cite: 6]

;; Automatically close brackets and quotes
(use-package elec-pair
  :ensure nil
  :hook (after-init . electric-pair-mode))[cite: 6]

;; Highlight matching parentheses
(use-package paren
  :ensure nil
  :hook (after-init . show-paren-mode))[cite: 6]

;; Persist minibuffer history across sessions
(use-package savehist
  :ensure nil
  :init
  (savehist-mode 1)
  :config
  (setq savehist-autosave-interval 60))       ; Auto-save minibuffer history every 60 seconds[cite: 6]

;; Track recently opened files
(use-package recentf
  :ensure nil
  :init
  (recentf-mode 1)
  :config
  (setq recentf-max-saved-items 200           ; Store up to 200 recent files
        recentf-max-menu-items 25
        recentf-exclude '("/tmp/" "/ssh:" "\\.git/" "elpa/")))[cite: 6]

;; Enhanced buffer management
(use-package ibuffer
  :ensure nil
  :bind ("C-x C-b" . ibuffer)
  :hook (ibuffer-mode . (lambda ()
                          (ibuffer-switch-to-saved-filter-groups "default")))
  :config
  (setq ibuffer-expert t                      ; Do not ask confirmation for unmodified buffers
        ibuffer-display-summary nil           ; Hide summary line at bottom
        ibuffer-use-other-window nil          ; Open ibuffer in current window
        ibuffer-show-empty-filter-groups nil  ; Hide empty filter groups
        ibuffer-default-sorting-mode 'filename/process
        ibuffer-title-face 'font-lock-doc-face
        ibuffer-use-header-line t
        ibuffer-default-shrink-to-minimum-size nil
        ;; Custom column layout for the buffer list
        ibuffer-formats
        '((mark modified read-only locked " "
                (name 30 30 :left :elide) " "
                (size 9 -1 :right) " "
                (mode 16 16 :left :elide) " "
                filename-and-process)
          (mark " "
                (name 16 -1) " "
                filename))
        ;; Group buffers by major mode (matching `yaml-ts-mode' used in `post-init-lang.el')
        ibuffer-saved-filter-groups
        '(("default"
           ("Org"        (mode . org-mode))
           ("YAML"       (or (mode . yaml-ts-mode)
                             (mode . yaml-mode)))
           ("Emacs Lisp" (mode . emacs-lisp-mode))
           ("Python"     (mode . python-mode))
           ("Text"       (mode . text-mode))
           ("Dired"      (mode . dired-mode))))))[cite: 2, 6]

;; Make duplicate buffer names unique using directory paths
(use-package uniquify
  :ensure nil
  :config
  (setq uniquify-buffer-name-style      'reverse
        uniquify-separator              " • "
        uniquify-after-kill-buffer-flag t
        uniquify-ignore-buffers-re      "^\\*"))[cite: 6]

;; Display available keybindings in a popup
(use-package which-key
  :ensure nil
  :init
  (which-key-mode 1)
  :config
  (setq which-key-separator " "
        which-key-prefix-prefix "… "
        which-key-max-display-columns 3
        which-key-idle-delay 1.0
        which-key-idle-secondary-delay 0.25
        which-key-add-column-padding 1
        which-key-max-description-length 40))[cite: 6]

;; Browse Unix man pages without external dependencies
(use-package woman
  :ensure nil
  :defer t
  :config
  (with-eval-after-load 'man
    (defvaralias 'woman-topic-history 'Man-topic-history)))[cite: 6]

;; ============================================================================
;; 3. Custom Load Paths & Modular Configuration
;; ============================================================================

(add-to-list 'load-path (expand-file-name "lisp" user-emacs-directory))
(add-to-list 'load-path (expand-file-name "user-lisp" user-emacs-directory))

;; Load `post-init-tempel' before `post-init-lang' so `my/tempel-setup-capf'
;; is already defined when YAML/Kubernetes/Ansible modes initialize.
(require 'post-init-theme)
(require 'post-init-complete)
(require 'post-init-tempel)
(require 'post-init-lang)
(require 'post-init-org)
(require 'post-init-pdf)
(require 'post-init-ghostel)[cite: 2, 5, 6]

(provide 'init)
;;; init.el ends here
