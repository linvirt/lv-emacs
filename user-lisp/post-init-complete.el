;;; post-init-complete.el --- Completion, help and diagnostics -*- lexical-binding: t; -*-

;;; Commentary:
;; Configuration for:
;;
;; - Help buffers
;; - Minibuffer completion
;; - In-buffer completion
;; - Completion-at-point functions
;; - Tempel templates
;; - Eglot
;; - Flymake
;; - Eldoc
;;
;; Corfu provides the in-buffer completion UI.
;; Vertico provides the minibuffer completion UI.
;; Cape and the active major mode provide CAPFs.
;; Orderless controls candidate matching.

;;; Code:

;;; External function declarations

;; Eglot
(declare-function eglot-completion-at-point "eglot" ())

;; Corfu extensions
(declare-function corfu-history-mode "corfu-history" (&optional arg))
(declare-function corfu-mouse-mode "corfu-mouse" (&optional arg))
(declare-function corfu-popupinfo-mode "corfu-popupinfo" (&optional arg))

;; Kind Icon
(declare-function kind-icon-margin-formatter "kind-icon" (metadata))

;; Vertico
(declare-function vertico-mode "vertico" (&optional arg))

;; Marginalia
(declare-function marginalia-mode "marginalia" (&optional arg))

;;; General completion behaviour and context menu

(use-package emacs
  :ensure nil
  :custom
  (tab-always-indent 'complete)
  (enable-recursive-minibuffers t)
  (read-extended-command-predicate #'command-completion-default-include-p)
  (minibuffer-prompt-properties
   '(read-only t cursor-intangible t face minibuffer-prompt))
  :config
  ;; On Emacs 30 and newer, do not add Ispell completion automatically to
  ;; text-mode buffers. `cape-dict' can be used explicitly if desired.
  (when (boundp 'text-mode-ispell-word-completion)
    (setq text-mode-ispell-word-completion nil)))

;;; Better help buffers

(use-package helpful
  :ensure t
  :commands (helpful-callable
             helpful-variable
             helpful-key
             helpful-command
             helpful-at-point)
  :bind (([remap describe-function] . helpful-callable)
         ([remap describe-variable] . helpful-variable)
         ([remap describe-key]      . helpful-key)
         ([remap describe-command]  . helpful-command)
         ("C-c C-d"                 . helpful-at-point)))

;;; In-buffer completion with Corfu

(use-package corfu
  :ensure t
  :bind (("M-i" . completion-at-point))
  :hook (after-init . global-corfu-mode)
  :custom
  (corfu-cycle t)
  (corfu-preview-current nil)
  (corfu-min-width 20)
  (corfu-on-exact-match 'insert)
  (corfu-quit-no-match t)
  (corfu-quit-at-boundary t))

;; These extensions are shipped with Corfu, but live in their own libraries.
;; Declaring them separately makes their definitions visible to the native
;; compiler and removes the "function is not known to be defined" warnings.

(use-package corfu-history
  :ensure nil
  :after corfu
  :config
  (corfu-history-mode 1))

(use-package corfu-mouse
  :ensure nil
  :after corfu
  :config
  (corfu-mouse-mode 1))

(use-package corfu-popupinfo
  :ensure nil
  :after corfu
  :custom
  (corfu-popupinfo-delay '(1.25 . 0.5))
  :config
  (corfu-popupinfo-mode 1))

;;; Completion candidate icons

(use-package kind-icon
  :ensure t
  :after corfu
  :config
  (add-to-list 'corfu-margin-formatters
               #'kind-icon-margin-formatter))

;;; Completion-at-point extensions

(use-package cape
  :ensure t
  :commands (cape-dabbrev
             cape-file
             cape-history
             cape-keyword
             cape-dict
             cape-elisp-block
             cape-elisp-symbol)
  :bind (("C-c p f" . cape-file)
         ("C-c p d" . cape-dabbrev)
         ("C-c p h" . cape-history)
         ("C-c p k" . cape-keyword)
         ("C-c p w" . cape-dict))
  :init
  ;; These act as fallback CAPFs. Major-mode and Eglot CAPFs retain priority.
  ;; A high hook depth places Cape near the end of the CAPF chain.
  (add-hook 'completion-at-point-functions #'cape-dabbrev 90)
  (add-hook 'completion-at-point-functions #'cape-file 90))

;;; Tempel templates

(use-package tempel
  :ensure t
  :commands (tempel-complete
             tempel-expand
             tempel-insert
             tempel-next
             tempel-previous
             tempel-done)
  :bind (("M-+" . tempel-complete)
         ("M-*" . tempel-insert)))

;;; Dabbrev

(use-package dabbrev
  :ensure nil
  :bind (("M-/"   . dabbrev-completion)
         ("C-M-/" . dabbrev-expand))
  :config
  (add-to-list 'dabbrev-ignored-buffer-regexps "\\` ")
  (dolist (mode '(authinfo-mode
                  doc-view-mode
                  pdf-view-mode
                  tags-table-mode))
    (add-to-list 'dabbrev-ignored-buffer-modes mode)))

;;; Completion matching

(use-package orderless
  :ensure t
  :custom
  ;; Let Orderless handle normal completion. Retain `basic' as a conservative
  ;; fallback for completion tables that expect standard matching.
  (completion-styles '(orderless basic))

  ;; Do not inherit category-specific defaults which could override the
  ;; completion styles configured above.
  (completion-category-defaults nil)

  ;; File completion benefits from conventional path component completion.
  (completion-category-overrides
   '((file (styles partial-completion))))

  (completion-ignore-case t))

;;; Consult commands

(use-package consult
  :ensure t
  :defer t
  :bind (("H-l"     . consult-line)
         ("M-g l"   . consult-line)
         ("H-m"     . consult-mark)
         ("M-g m"   . consult-mark)
         ("H-r"     . consult-ripgrep)
         ("M-y"     . consult-yank-pop)
         ("C-x 4 b" . consult-buffer-other-window)
         ("C-x t b" . consult-buffer-other-tab)
         ([remap Info-search]  . consult-info)
         ([remap list-buffers] . ibuffer)))

;;; Minibuffer completion with Vertico

(use-package vertico
  :ensure t
  :demand t
  :custom
  (vertico-cycle t)
  :init
  (vertico-mode 1)
  :config
  (setq read-buffer-completion-ignore-case t
        read-file-name-completion-ignore-case t))

(use-package vertico-multiform
  :ensure nil
  :after vertico
  :bind (:map vertico-map
              ("RET"   . vertico-directory-enter)
              ("DEL"   . vertico-directory-delete-char)
              ("M-DEL" . vertico-directory-delete-word))
  :hook (rfn-eshadow-update-overlay . vertico-directory-tidy))

;;; Minibuffer annotations

(use-package marginalia
  :ensure t
  :after vertico
  :custom
  (marginalia-align 'right)
  :init
  (marginalia-mode 1)
  :config
  ;; Keep these face overrides in `:config' so they apply after Marginalia loads,
  ;; while keeping in mind that fixed colors may need adjustment across themes.
  (set-face-attribute 'marginalia-documentation nil
                      :inherit nil
                      :slant 'italic
                      :foreground "grey43")
  (set-face-attribute 'marginalia-key nil
                      :foreground "#00ff5f"))

;;; File and directory search

(use-package affe
  :ensure t
  :defer t
  :bind (("H-f"   . affe-find-file-home)
         ("H-M-f" . affe-find-file-dwim)
         ("H-s"   . affe-find-directory-home))
  :custom
  (affe-count 5000))

;;; Eglot and CAPF

(defvar lv-k8s-mode)

(defun my/eglot-setup-capf ()
  "Prioritise Eglot completion in Ansible and Kubernetes buffers."
  (when (and (or (bound-and-true-p lv-ansible-mode)
                 (bound-and-true-p lv-k8s-mode))
             (memq #'eglot-completion-at-point
                   completion-at-point-functions))
    (setq-local completion-at-point-functions
                (cons #'eglot-completion-at-point
                      (remove #'eglot-completion-at-point
                              completion-at-point-functions)))))

;; Hook into both mode hooks and `eglot-managed-mode-hook' so CAPF ordering
;; applies regardless of whether Eglot or the minor mode is activated first.
(add-hook 'lv-k8s-mode-hook #'my/eglot-setup-capf)
(add-hook 'lv-ansible-mode-hook #'my/eglot-setup-capf)

;;; Eglot and language servers

(defvar lv-ansible-mode)

(defvar lv-ansible-language-server-script
  (expand-file-name
   "~/.local/lib/ansible-language-server/server.js")
  "Path to the Ansible language server entry script.")

(defun lv-ansible--eglot-contact (_interactive)
  "Return the Ansible language server command.

Return nil unless `lv-ansible-mode' is active in the current buffer."
  (when (bound-and-true-p lv-ansible-mode)
    (list "node"
          lv-ansible-language-server-script
          "--stdio")))

(defun my/eglot-check-ansible-server ()
  "Warn when the configured Ansible language server cannot be found.

This check is only performed when `lv-ansible-mode' is active."
  (when (and (bound-and-true-p lv-ansible-mode)
             (not (file-readable-p
                   lv-ansible-language-server-script)))
    (display-warning
     'eglot
     (format "Ansible language server script is not readable: %s"
             lv-ansible-language-server-script)
     :warning)))

(defun my/yaml-eglot-contact (_interactive)
  "Return the appropriate YAML language server command."
  (cond
   ((bound-and-true-p lv-ansible-mode)
    (list "node"
          lv-ansible-language-server-script
          "--stdio"))

   ((bound-and-true-p lv-k8s-mode)
    '("yaml-language-server" "--stdio"))))

(use-package eglot
  :ensure nil
  :commands (eglot
             eglot-ensure
             eglot-shutdown
             eglot-reconnect
             eglot-rename
             eglot-format
             eglot-code-actions)
  :hook
  (eglot-managed-mode . my/eglot-setup-capf)
  (eglot-managed-mode . my/eglot-check-ansible-server)
  :custom
  ;; Keep control over completion matching in this configuration.
  (eglot-stay-out-of '(completion-styles))
  :config
  (add-to-list 'eglot-server-programs
               '(yaml-ts-mode . my/yaml-eglot-contact)))

;;; Diagnostics with Flymake

(declare-function flymake-eldoc-function "flymake" (&rest args))

(defun my/flymake-eldoc-setup ()
  "Add Flymake diagnostics as a buffer-local Eldoc source."
  (add-hook 'eldoc-documentation-functions
            #'flymake-eldoc-function
            nil
            t))

(use-package flymake
  :ensure nil
  :hook (flymake-mode . my/flymake-eldoc-setup)
  :custom
  (flymake-no-changes-timeout 0.5))

;;; Documentation with Eldoc

(defun my/toggle-eldoc-window ()
  "Toggle the Eldoc side window without changing the selected window."
  (interactive)
  (let* ((buffer
          (or (get-buffer "*eldoc*")
              (save-window-excursion
                (call-interactively #'eldoc-doc-buffer)
                (get-buffer "*eldoc*"))))
         (window
          (and buffer
               (get-buffer-window buffer t))))
    (cond
     (window
      (delete-window window))

     (buffer
      ;; Refresh documentation before displaying the buffer.
      (eldoc-print-current-symbol-info)
      (save-selected-window
        (display-buffer buffer))))))

(use-package eldoc
  :ensure nil
  :bind ("C-h ." . my/toggle-eldoc-window)
  :custom
  (eldoc-documentation-strategy 'eldoc-documentation-compose)
  (eldoc-echo-area-use-multiline-p t)
  (eldoc-echo-area-prefer-doc-buffer t)
  (eldoc-idle-delay 0.2)
  :config
  (add-to-list
   'display-buffer-alist
   '("\\*eldoc\\*"
     (display-buffer-in-side-window)
     (side . right)
     (slot . 0)
     (window-width . 0.30)
     (dedicated . t)
     (window-parameters
      . ((no-other-window . t)
         (no-delete-other-windows . t))))))

(provide 'post-init-complete)
;;; post-init-complete.el ends here
