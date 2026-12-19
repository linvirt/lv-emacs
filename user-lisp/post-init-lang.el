;;; post-init-lang.el --- Language support and formatters -*- lexical-binding: t; -*-

;;; Commentary:
;; Configuration for writing modes, whitespace cleanup, markup and data
;; formats, indentation guides, Kubernetes and Ansible YAML tooling, and
;; automatic code formatting with Apheleia.

;;; Code:

;;; Forward Declarations

(declare-function my/tempel-setup-capf "post-init-tempel" ())
(declare-function eglot-ensure "eglot" ())
(declare-function eglot--current-server "eglot" ())
(declare-function lv-ansible-doc-eldoc "lv-ansible-doc" (callback &rest _ignored))
(declare-function lv-ansible-doc-eldoc-setup "lv-ansible-doc" ())

;;; Prose & Visual Layout

(use-package olivetti
  :ensure t
  :diminish olivetti-mode
  :hook ((org-mode . olivetti-mode)
         (org-mode . variable-pitch-mode)
         (org-mode . (lambda () (electric-indent-local-mode -1))))
  :config
  (setq olivetti-body-width                      130
        olivetti-minimum-body-width              79
        olivetti-recall-visual-line-mode-entry-state t))

;;; Indentation & Whitespace Cleanup

(use-package stripspace
  :ensure t
  :commands stripspace-local-mode
  :hook ((prog-mode . stripspace-local-mode)
         (text-mode . stripspace-local-mode)
         (conf-mode . stripspace-local-mode))
  :init
  (setq stripspace-only-if-initially-clean nil
        stripspace-restore-column t))

;;; Markup & Config Formats

(use-package markdown-mode
  :ensure t
  :defer t
  :mode
  (("README\\.md\\'" . gfm-mode)
   ("\\.md\\'" . markdown-mode)
   ("\\.Rmd\\'" . markdown-mode)
   ("\\.markdown\\'" . markdown-mode))
  :config
  (setq markdown-command "multimarkdown"
        markdown-enable-math t
        markdown-fontify-code-blocks-natively t)
  :bind
  (:map markdown-mode-map
        ("C-c C-e" . markdown-do)
        ("M-p" . markdown-previous-visible-heading)
        ("M-n" . markdown-next-visible-heading)))

(use-package ini-mode
  :ensure t
  :defer t
  :mode ("\\.ini\\'" . ini-mode))

;;; YAML, Templates & JSON

(use-package yaml-ts-mode
  :ensure nil
  :mode "\\.ya?ml\\'"
  :hook (yaml-ts-mode . flymake-mode))

(use-package yaml-pro
  :ensure t
  :defer t
  :hook (yaml-ts-mode . yaml-pro-ts-mode)
  :config
  (define-key yaml-pro-ts-mode-map (kbd "C-c '") nil))

(use-package jinja2-mode
  :ensure t
  :mode (rx ".j2" string-end))

(use-package json-mode
  :ensure t
  :defer t
  :mode ("\\.json\\'" . json-mode))

;;; Indentation Guides

(use-package indent-bars
  :ensure t
  :hook ((python-mode yaml-ts-mode) . indent-bars-mode))

;;; Kubernetes Tooling

(defvar lv-k8s-mode-doc-url "https://kubernetes.io/docs/reference/kubernetes-api/"
  "Base documentation URL used when inspecting Kubernetes resources.")

(defun lv-emacs--k8s-file-p ()
  "Return non-nil if the current buffer contains a Kubernetes manifest."
  (or
   ;; Check path before resolving symlinks (`file-truename') to avoid
   ;; unnecessary filesystem or TRAMP latency.
   (and buffer-file-name
        (string-match-p
         "/\\(k8s\\|kubernetes\\|manifests?\\|deploy\\|deployments?\\|charts?\\)/"
         buffer-file-name))

   ;; Detect Kubernetes manifests by content.
   (save-excursion
     (let ((limit (min (point-max) 4000)))
       (and
        (progn
          (goto-char (point-min))
          (re-search-forward
           "^[[:space:]]*apiVersion:[[:space:]]*\\S-+"
           limit t))
        (progn
          (goto-char (point-min))
          (re-search-forward
           "^[[:space:]]*kind:[[:space:]]*\\S-+"
           limit t)))))))

(defun lv-k8s-mode-open-docs ()
  "Open Kubernetes reference documentation in the configured browser."
  (interactive)
  (let ((browse-url-browser-function
         (or (and (boundp 'k8s-search-documentation-browser-function)
                  k8s-search-documentation-browser-function)
             browse-url-browser-function)))
    (browse-url lv-k8s-mode-doc-url)))

(define-minor-mode lv-k8s-mode
  "Lightweight Kubernetes minor mode for `yaml-ts-mode' compatible with Tempel."
  :lighter " K8s"
  ;; Use `C-c C-k' for Kubernetes commands to avoid colliding with
  ;; Ansible's `C-c C-a' prefix.
  :keymap (let ((map (make-sparse-keymap)))
            (define-key map (kbd "C-c C-k a") #'lv-k8s-doc-at-point)
            (define-key map (kbd "C-c C-k d") #'lv-k8s-mode-open-docs)
            map)
  (when (and lv-k8s-mode
             (fboundp 'my/tempel-setup-capf))
    (my/tempel-setup-capf)))

(use-package lv-k8s-doc
  :ensure nil
  :load-path "lisp"
  :commands (lv-k8s-doc-at-point
             lv-k8s-doc-refresh)
  :autoload (lv-k8s-doc-eldoc-setup
             lv-k8s-doc-eldoc))

(defun my/k8s-eldoc-setup ()
  "Configure Kubernetes Eldoc in the current buffer."
  (if (bound-and-true-p lv-k8s-mode)
      ;; Load with `NOERROR' so a missing local library does not break
      ;; enabling `lv-k8s-mode'.
      (when (require 'lv-k8s-doc nil t)
        (lv-k8s-doc-eldoc-setup))
    (remove-hook 'eldoc-documentation-functions
                 #'lv-k8s-doc-eldoc
                 t)))
(add-hook 'lv-k8s-mode-hook #'my/k8s-eldoc-setup)

(use-package kubed
  :ensure t
  :bind-keymap ("C-c k" . kubed-prefix-map)
  :bind (:map kubed-prefix-map
              ("t" . kubed-transient)))

;;; Ansible Tooling

(defvar lv-ansible-vault-password-file nil
  "Optional path to an Ansible vault password file.")

(defun lv-emacs--ansible-file-p ()
  "Return non-nil if the current buffer likely belongs to an Ansible project."
  (or (and buffer-file-name
           (string-match-p
            "/\\(playbooks?\\|roles?\\|tasks?\\|handlers?\\|vars\\|defaults\\|group_vars\\|host_vars\\|inventories?\\)/"
            buffer-file-name))
      (save-excursion
        (goto-char (point-min))
        (re-search-forward "^[[:space:]]*-?[[:space:]]*\\(hosts\\|tasks\\|roles\\|handlers\\|pre_tasks\\|post_tasks\\):"
                           (min (point-max) 4000) t))))

(defun lv-ansible-set-vault-password-file (file)
  "Set `lv-ansible-vault-password-file' interactively to FILE."
  (interactive "fAnsible vault password file: ")
  (setq-local lv-ansible-vault-password-file (expand-file-name file)))

(define-minor-mode lv-ansible-mode
  "Lightweight Ansible minor mode for `yaml-ts-mode'."
  :lighter " Ansible"
  :keymap (let ((map (make-sparse-keymap)))
            (define-key map (kbd "C-c C-a v")
                        #'lv-ansible-set-vault-password-file)
            (define-key map (kbd "C-c C-a d")
                        #'lv-ansible-doc-at-point)
            map)
  (if lv-ansible-mode
      (progn
        ;; Enable Tempel completion when available.
        (when (fboundp 'my/tempel-setup-capf)
          (my/tempel-setup-capf))
        ;; Enable Ansible documentation integration via Eldoc without failing
        ;; if the local helper library is absent.
        (when (require 'lv-ansible-doc nil t)
          (lv-ansible-doc-eldoc-setup)))
    ;; Clean up buffer-local Eldoc integration when disabling the mode.
    (remove-hook 'eldoc-documentation-functions
                 #'lv-ansible-doc-eldoc
                 t)))

(use-package lv-ansible-doc
  :ensure nil
  :load-path "lisp"
  :commands (lv-ansible-doc
             lv-ansible-doc-at-point))

;;; YAML Context Detection

(defun lv-emacs-setup-yaml-context ()
  "Configure Kubernetes or Ansible support for the current `yaml-ts-mode' buffer."
  (when (derived-mode-p 'yaml-ts-mode)
    (cond
     ((lv-emacs--k8s-file-p)
      (lv-k8s-mode 1)
      (eglot-ensure))
     ((lv-emacs--ansible-file-p)
      (lv-ansible-mode 1)
      ;; Start Eglot if available and no server is currently attached.
      (when (and (fboundp 'eglot-ensure)
                 (not (and (fboundp 'eglot--current-server)
                           (eglot--current-server))))
        (eglot-ensure))))))

(add-hook 'yaml-ts-mode-hook #'lv-emacs-setup-yaml-context)

;;; Lilypond

;; LilyPond documentation backend
(use-package lv-lilypond-doc
  :ensure nil
  :load-path "lisp"
  :commands (lv-lilypond-doc-open
             lv-lilypond-doc-commands
             lv-lilypond-doc-lookup)
  :hook (lv-lilypond-ts-mode . lv-lilypond-doc-eldoc-setup))

(use-package lv-lilypond-internals
  :ensure nil
  :load-path "lisp"
  :commands (lv-lilypond-internals-grobs
             lv-lilypond-internals-grob-info
             lv-lilypond-internals-clear-cache))

;; LilyPond completion
(use-package lv-lilypond-completion
  :load-path "lisp"
  :ensure nil
  :after lv-lilypond-ts
  :hook (lv-lilypond-ts-mode . lv-lilypond-completion-setup))

;; Lilypond compile
(use-package lv-lilypond-compile
  :ensure nil
  :load-path "lisp"
  :after lv-lilypond-ts-mode
  :commands (lv-lilypond-compile))

;; Lilypond Treesitter configuration
(use-package lv-lilypond-ts
  :ensure nil
  :bind
  (:map lv-lilypond-ts-mode-map
        ("C-c C-c" . lv-lilypond-compile)
	("C-c C-p" . lv-lilypond-preview))
  :load-path "lisp"
  :commands (lv-lilypond-ts-mode
             lv-lilypond-ts-install-grammar)
  :mode (("\\.ly\\'" . lv-lilypond-ts-mode)
         ("\\.ily\\'" . lv-lilypond-ts-mode))
  :hook (lv-lilypond-ts-mode . my/tempel-setup-capf))

(use-package lv-lilypond-preview
  :ensure nil
  :commands (lv-lilypond-preview)
  :load-path "lisp"
  :after lv-lilypond-ts-mode)

;;; Code Formatting

(use-package apheleia
  :ensure t
  :hook (after-init . apheleia-global-mode)
  :config
  ;; Skip formatting Jinja2 templates to avoid breaking template tags.
  (add-to-list 'apheleia-inhibit-functions
               (lambda () (derived-mode-p 'jinja2-mode))))

(provide 'post-init-lang)
;;; post-init-lang.el ends here
