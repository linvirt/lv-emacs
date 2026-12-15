;;; post-init-tempel.el --- Tempel snippets and custom elements -*- lexical-binding: t; -*-
;;;
;;; LV-Emacs --- Tempel Configuration & Snippet Extensions
;;;
;;; Commentary:
;; Central configuration for Tempel, template collections, CAPF integration,
;; and custom template elements (such as Kubernetes labels).

;;; Code:

(require 'cl-lib)

(defun my/tempel-setup-capf ()
  "Add `tempel-expand' to buffer-local `completion-at-point-functions'."
  (unless (memq #'tempel-expand completion-at-point-functions)
    (setq-local completion-at-point-functions
                (cons #'tempel-expand
                      completion-at-point-functions))))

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
  (tempel-path (expand-file-name "templates/*.eld" user-emacs-directory))
  :config
  (add-to-list 'tempel-user-elements #'my/tempel-klabels))

(use-package tempel-collection
  :ensure t
  :after tempel)

(provide 'post-init-tempel)
;;; post-init-tempel.el ends here
