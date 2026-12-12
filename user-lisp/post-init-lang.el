;;; post-init-lang.el --- Language support and formatters -*- lexical-binding: t; -*-
;;;
;;; LV-Emacs --- Prose, Markup, Data Formats & Code Tooling
;;;
;;; Commentary:
;; Configuration for writing modes, indentation guides, whitespace cleanup,
;; markup/data languages, Kubernetes/Ansible tooling, Flymake, and Apheleia.

;;; Code:

;; --- Prose & Visual Layout ---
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

;; --- Indentation & Whitespace Cleanup ---
(use-package indent-bars
  :ensure t
  ;; TODO: Revisit mode hooks when replacing legacy ansible-mode and updating YAML modes
  :hook ((python-mode yaml-mode ansible-mode) . indent-bars-mode))

(use-package stripspace
  :ensure t
  :commands stripspace-local-mode
  :hook ((prog-mode . stripspace-local-mode)
         (text-mode . stripspace-local-mode)
         (conf-mode . stripspace-local-mode))
  :init
  (setq stripspace-only-if-initially-clean nil
        stripspace-restore-column t))

;; --- Markup & Config Formats ---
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

;; --- YAML, Templates & JSON ---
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

;; --- Indentation & Whitespace Cleanup ---
(use-package indent-bars
  :ensure t
  :hook ((python-mode yaml-ts-mode) . indent-bars-mode))

;; --- Kubernetes ---

(defvar lv-emacs-k8s-doc-url "https://kubernetes.io/docs/reference/kubernetes-api/"
  "Base documentation URL used when inspecting Kubernetes resources.")

(defun lv-emacs--k8s-file-p ()
  "Return non-nil if the current buffer likely contains a Kubernetes manifest."
  (or (and buffer-file-name
           (string-match-p
            "/\\(k8s\\|kubernetes\\|manifests?\\|deploy\\|deployments?\\|charts?\\)/"
            (file-truename buffer-file-name)))
      (save-excursion
        (goto-char (point-min))
        (and (re-search-forward "^[[:space:]]*apiVersion:[[:space:]]*\\S-+"
                                (min (point-max) 4000) t)
             (re-search-forward "^[[:space:]]*kind:[[:space:]]*\\S-+"
                                (min (point-max) 4000) t)))))

(define-minor-mode lv-emacs-k8s-mode
  "Lightweight Kubernetes minor mode for `yaml-ts-mode' compatible with Tempel."
  :lighter " K8s"
  :keymap (let ((map (make-sparse-keymap)))
            (define-key map (kbd "C-c C-k d") #'lv-emacs-k8s-open-docs)
            map)
  (when (fboundp 'lv-emacs--tempel-setup-capf)
    (lv-emacs--tempel-setup-capf)))

(defun lv-emacs-k8s-open-docs ()
  "Open Kubernetes reference documentation in the configured browser."
  (interactive)
  (let ((browse-url-browser-function (or (and (boundp 'k8s-search-documentation-browser-function)
                                            k8s-search-documentation-browser-function)
                                         browse-url-browser-function)))
    (browse-url lv-emacs-k8s-doc-url)))

(defun lv-emacs-k8s-maybe-enable ()
  "Enable `lv-emacs-k8s-mode' in `yaml-ts-mode' buffers that look like Kubernetes."
  (when (and (derived-mode-p 'yaml-ts-mode)
             (lv-emacs--k8s-file-p))
    (lv-emacs-k8s-mode 1)))

(add-hook 'yaml-ts-mode-hook #'lv-emacs-k8s-maybe-enable)

(use-package kubed
  :ensure t
  :bind-keymap ("C-c k" . kubed-prefix-map)
  :bind (:map kubed-prefix-map
              ("t" . kubed-transient)))

;; --- Ansible ---

(defvar lv-emacs-ansible-vault-password-file nil
  "Optional path to an Ansible vault password file.")

(defun lv-emacs--ansible-file-p ()
  "Return non-nil if the current buffer likely belongs to an Ansible project."
  (or (and buffer-file-name
           (string-match-p
            "/\\(playbooks?\\|roles?\\|tasks?\\|handlers?\\|vars\\|defaults\\|group_vars\\|host_vars\\|inventories?\\)/"
            (file-truename buffer-file-name)))
      (save-excursion
        (goto-char (point-min))
        (re-search-forward "^[[:space:]]*-?[[:space:]]*\\(hosts\\|tasks\\|roles\\|handlers\\|pre_tasks\\|post_tasks\\):"
                           (min (point-max) 4000) t))))

(define-minor-mode lv-emacs-ansible-mode
  "Lightweight Ansible minor mode for `yaml-ts-mode' compatible with Tempel."
  :lighter " Ansible"
  :keymap (let ((map (make-sparse-keymap)))
            (define-key map (kbd "C-c C-a v") #'lv-emacs-ansible-set-vault-password-file)
            map)
  (when (fboundp 'lv-emacs--tempel-setup-capf)
    (lv-emacs--tempel-setup-capf)))

(defun lv-emacs-ansible-set-vault-password-file (file)
  "Set `lv-emacs-ansible-vault-password-file' interactively to FILE."
  (interactive "fAnsible vault password file: ")
  (setq-local lv-emacs-ansible-vault-password-file (expand-file-name file)))

(defun lv-emacs-ansible-maybe-enable ()
  "Enable `lv-emacs-ansible-mode' in `yaml-ts-mode' buffers that look like Ansible."
  (when (and (derived-mode-p 'yaml-ts-mode)
             (lv-emacs--ansible-file-p))
    (lv-emacs-ansible-mode 1)))

(add-hook 'yaml-ts-mode-hook #'lv-emacs-ansible-maybe-enable)

(use-package ansible-doc-modern
  :ensure nil
  :defer t
  :init
  (require 'ansible-doc-modern)
  :commands (ansible-doc-modern))

;; --- Diagnostics & Formatting ---
(use-package flymake
  :hook (prog-mode . flymake-mode)
  :bind
  (:map flymake-mode-map
        ("C-c ! l" . flymake-show-buffer-diagnostics)
        ("C-c ! n" . flymake-goto-next-error)
        ("C-c ! p" . flymake-goto-prev-error)))

(use-package apheleia
  :ensure t
  :hook (after-init . apheleia-global-mode)
  :config
  ;; Skip formatting Jinja2 templates to avoid breaking template tags
  (add-to-list 'apheleia-inhibit-functions
               (lambda () (derived-mode-p 'jinja2-mode))))

(provide 'post-init-lang)
;;; post-init-lang.el ends here
