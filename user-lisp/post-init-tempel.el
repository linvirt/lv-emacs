;;; post-init-tempel.el --- Tempel snippets and custom elements -*- lexical-binding: t; -*-
;;;
;;; LV-Emacs --- Tempel Configuration & Snippet Extensions
;;;
;;; Commentary:
;; Central configuration for Tempel, template collections, CAPF integration,
;; and custom template elements (such as Kubernetes labels)[cite: 5].

;;; Code:

(require 'cl-lib)[cite: 5]

(defvar lv-ansible-mode)
(declare-function my/eglot-setup-capf "post-init-complete" ())

(defun my/tempel-setup-capf ()
  "Enable Tempel completion in the current buffer."
  ;; Register at depth 0 so Tempel participates early in `completion-at-point-functions'.
  (add-hook 'completion-at-point-functions
            #'tempel-complete 0 t)

  ;; Re-apply Eglot CAPF priority in Ansible buffers after adding Tempel so
  ;; LSP completion remains preferred over template completion.
  (when (and (bound-and-true-p lv-ansible-mode)
             (fboundp 'my/eglot-setup-capf))
    (my/eglot-setup-capf)))

(defun my/tempel-klabels (elt _fields)
  "Expand Kubernetes recommended labels.

(klabels INDENT) creates named Tempel fields.
(klabels-ref INDENT) references the previously defined fields."
  (when (memq (car-safe elt) '(klabels klabels-ref))
    (let* ((reference-p (eq (car elt) 'klabels-ref))
           (indent (or (cadr elt) 0))
           (i (make-string indent ?\s))
           (li (make-string (+ indent 2) ?\s))
           (field
            (lambda (prompt name)
              (if reference-p
                  `(s ,name)
                `(p ,prompt ,name)))))
      ;; Return a Tempel `l' (list) element composed of literal lines,
      ;; newlines (`n'), and field prompts (`p') or saved references (`s').
      (cons
       'l
       (list
        (concat i "labels:") 'n
        (concat li "app.kubernetes.io/name: ")
        (funcall field "name" 'name) 'n
        (concat li "app.kubernetes.io/instance: ")
        (funcall field "instance" 'instance) 'n
        (concat li "app.kubernetes.io/version: \"")
        (funcall field "version" 'version) "\"" 'n
        (concat li "app.kubernetes.io/component: ")
        (funcall field "component" 'component) 'n
        (concat li "app.kubernetes.io/part-of: ")
        (funcall field "part-of" 'part-of) 'n
        (concat li "app.kubernetes.io/managed-by: ")
        (funcall field "managed-by" 'managed-by) 'n)))))

(use-package tempel
  :ensure t
  :functions (tempel-expand)
  :bind (("M-+" . tempel-complete)
         ("M-*" . tempel-insert)
         :map tempel-map
         ("TAB" . tempel-next)
         ("<backtab>" . tempel-previous))
  :hook ((conf-mode prog-mode text-mode lv-k8s-mode lv-ansible-mode) . my/tempel-setup-capf)
  :custom
  (tempel-path
    (list
      (expand-file-name "templates/k8s/*.eld"
                        user-emacs-directory)
      (expand-file-name "templates/lilypond/*.eld"
                        user-emacs-directory)))
  :config
  ;; Register custom `(klabels ...)' and `(klabels-ref ...)' template elements.
  (add-to-list 'tempel-user-elements #'my/tempel-klabels))

(use-package tempel-collection
  :ensure t
  :after tempel)

(provide 'post-init-tempel)
;;; post-init-tempel.el ends here
