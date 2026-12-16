;;; lv-k8s-doc.el --- Kubernetes documentation viewer -*- lexical-binding: t; -*-

;;; Commentary:
;; Display Kubernetes resource and field documentation using
;; `kubectl explain' and Tree-sitter YAML parsing, with both an
;; interactive documentation buffer and asynchronous Eldoc support.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'treesit)

(defgroup lv-k8s-doc nil
  "Kubernetes documentation viewer."
  :group 'tools
  :prefix "lv-k8s-doc-")

(defcustom lv-k8s-doc-command "kubectl"
  "Executable used to retrieve Kubernetes documentation."
  :type 'string
  :group 'lv-k8s-doc)

(defvar-local lv-k8s-doc--current-target nil
  "Currently displayed Kubernetes documentation target.")

(defvar-local lv-k8s-doc--current-version nil
  "API version of the currently displayed resource.")

(defvar-local lv-k8s-doc--current-context nil
  "Kubernetes context of the currently displayed resource.")

;;; Eldoc state

(defvar lv-k8s-doc--description-cache
  (make-hash-table :test #'equal)
  "Cache of Kubernetes field descriptions keyed by (CONTEXT VERSION TARGET).")

(defvar lv-k8s-doc--pending
  (make-hash-table :test #'equal)
  "In-flight asynchronous documentation requests keyed by (CONTEXT VERSION TARGET).")

(defvar-local lv-k8s-doc--context nil
  "Kubernetes context used for documentation in this buffer.")

;;; Tree-sitter helpers

(defun lv-k8s-doc--mapping-pair-p (node)
  "Return non-nil if NODE represents a YAML mapping pair."
  (and node
       (member (treesit-node-type node)
               '("block_mapping_pair" "flow_pair"))))

(defun lv-k8s-doc--key-at-point ()
  "Return the YAML mapping pair whose key contains point."
  (when (and (derived-mode-p 'yaml-ts-mode)
             (treesit-ready-p 'yaml))
    (let ((node (treesit-node-at (point) 'yaml))
          (pos (point))
          result)
      ;; Walk up to the nearest mapping pair whose key spans POS.
      (while (and node (not result))
        (when (lv-k8s-doc--mapping-pair-p node)
          (when-let* ((key (treesit-node-child-by-field-name node "key")))
            (when (and (<= (treesit-node-start key) pos)
                       (<= pos (treesit-node-end key)))
              (setq result node))))
        (setq node (treesit-node-parent node)))
      result)))

(defun lv-k8s-doc--pair-name (pair)
  "Return the key name belonging to YAML mapping PAIR."
  (when-let* ((key (treesit-node-child-by-field-name pair "key")))
    (string-trim (treesit-node-text key t))))

(defun lv-k8s-doc--document-at-point ()
  "Return the Tree-sitter YAML document containing point."
  (when (and (derived-mode-p 'yaml-ts-mode)
             (treesit-ready-p 'yaml))
    (let ((node (treesit-node-at (point) 'yaml)))
      (while (and node
                  (not (equal (treesit-node-type node) "document")))
        (setq node (treesit-node-parent node)))
      node)))

;;; Kubernetes resource detection

(defun lv-k8s-doc--resource-info ()
  "Return (KIND API-VERSION) for the current YAML document.

Only top-level kind and apiVersion declarations are considered."
  (when-let* ((document (lv-k8s-doc--document-at-point)))
    (save-excursion
      (save-restriction
        (narrow-to-region
         (treesit-node-start document)
         (treesit-node-end document))
        (goto-char (point-min))
        (let (kind version)
          (while (re-search-forward
                  "^\\(kind\\|apiVersion\\):[ \t]*\\([^ \t\n#]+\\)"
                  nil t)
            (let ((key (match-string-no-properties 1))
                  (value (match-string-no-properties 2)))
              (pcase key
                ("kind" (setq kind value))
                ("apiVersion" (setq version value)))))
          (when (and kind version)
            (list kind version)))))))

;;; Field path detection

(defun lv-k8s-doc--field-path-at-point ()
  "Return the Kubernetes field path at point.

The path is derived from enclosing YAML mapping pairs.
Sequence items are skipped automatically."
  (when-let* ((pair (lv-k8s-doc--key-at-point)))
    (let ((node pair)
          fields)
      (while node
        (when (lv-k8s-doc--mapping-pair-p node)
          (when-let* ((name (lv-k8s-doc--pair-name node)))
            (push name fields)))
        (setq node (treesit-node-parent node)))

      ;; `kind' and `apiVersion' identify the resource rather than schema fields.
      (unless (member (car fields) '("kind" "apiVersion"))
        (string-join fields ".")))))

;;; Resolve documentation target

(defun lv-k8s-doc--target-at-point ()
  "Return (TARGET API-VERSION) for the Kubernetes field at point."
  (when-let* ((resource (lv-k8s-doc--resource-info)))
    (let* ((kind (car resource))
           (version (cadr resource))
           (field (lv-k8s-doc--field-path-at-point))
           (target (if (and field
                            (not (string-empty-p field)))
                       (concat kind "." field)
                     kind)))
      (list target version))))

(defun lv-k8s-doc--explain-args (target version &optional context)
  "Build `kubectl explain' arguments for TARGET, VERSION, and optional CONTEXT."
  (append
   (list lv-k8s-doc-command)
   (when (and context (not (string-empty-p context)))
     (list "--context" context))
   (list "explain"
         target
         (concat "--api-version=" version))))

;;; Documentation buffer

(defvar-keymap lv-k8s-doc-mode-map
  :doc "Keymap for Kubernetes documentation."
  :parent special-mode-map
  "g" #'lv-k8s-doc-refresh
  "q" #'quit-window)

(define-derived-mode lv-k8s-doc-mode special-mode "Kubernetes-Doc"
  "Major mode for displaying Kubernetes documentation."
  (setq-local truncate-lines nil))

;;; Documentation retrieval

(defun lv-k8s-doc--explain (target version &optional context)
  "Display `kubectl explain' output for TARGET using VERSION and CONTEXT."
  (let ((buffer (get-buffer-create "*Kubernetes Doc*"))
        (effective-context (or context lv-k8s-doc--context)))

    ;; Terminate any in-flight request before reusing the documentation buffer.
    (when-let* ((process (get-buffer-process buffer)))
      (set-process-sentinel process nil)
      (delete-process process))

    (with-current-buffer buffer
      (lv-k8s-doc-mode)
      (let ((inhibit-read-only t))
        (erase-buffer)
        (insert (format "Kubernetes: %s\nAPI version: %s%s\n\n"
                        target
                        version
                        (if effective-context
                            (format "\nContext: %s" effective-context)
                          "")))
        (insert "Loading documentation...\n"))

      (setq lv-k8s-doc--current-target target
            lv-k8s-doc--current-version version
            lv-k8s-doc--current-context effective-context))

    (display-buffer buffer)

    (make-process
     :name "lv-k8s-doc"
     :buffer buffer
     :command (lv-k8s-doc--explain-args target version effective-context)
     :noquery t
     :sentinel
     (lambda (process _event)
       (when (memq (process-status process) '(exit signal))
         (when (buffer-live-p buffer)
           (with-current-buffer buffer
             (let ((inhibit-read-only t))
               (save-excursion
                 (goto-char (point-min))
                 (when (search-forward "Loading documentation...\n" nil t)
                   (replace-match "" t t)))

               (unless (and (eq (process-status process) 'exit)
                            (zerop (process-exit-status process)))
                 (goto-char (point-max))
                 (insert
                  (format "\nDocumentation request failed (%s).\n"
                          (process-exit-status process))))))))))))

;;; Extract descriptions from kubectl output

(defun lv-k8s-doc--parse-description ()
  "Extract the DESCRIPTION section from `kubectl explain' output."
  (save-excursion
    (goto-char (point-min))
    (when (re-search-forward "^DESCRIPTION:[ \t]*$" nil t)
      (let ((start (point))
            (end (or (and
                      (re-search-forward
                       "^\\(FIELDS\\|RESOURCE\\|VERSION\\|KIND\\|TYPE\\):"
                       nil t)
                      (match-beginning 0))
                     (point-max))))
        (let ((description
               (string-trim
                (buffer-substring-no-properties start end))))
          (unless (string-empty-p description)
            ;; Collapse line breaks and runs of whitespace for compact Eldoc display.
            (replace-regexp-in-string "[ \t\n]+" " " description)))))))

;;; Async documentation retrieval

(defun lv-k8s-doc--fetch-description (target version context)
  "Fetch documentation for TARGET and VERSION in CONTEXT asynchronously."
  (let ((key (list context version target))
        (source-buffer (current-buffer)))

    (unless (or (gethash key lv-k8s-doc--description-cache)
                (gethash key lv-k8s-doc--pending))

      (let ((out-buffer (generate-new-buffer " *lv-k8s-eldoc*"))
            (err-buffer (generate-new-buffer " *lv-k8s-eldoc-errors*")))

        (puthash key t lv-k8s-doc--pending)

        (condition-case err
            (make-process
             :name "lv-k8s-eldoc"
             :buffer out-buffer
             :stderr err-buffer
             :command (lv-k8s-doc--explain-args target version context)
             :noquery t
             :sentinel
             (lambda (process _event)
               (when (memq (process-status process) '(exit signal))
                 (remhash key lv-k8s-doc--pending)

                 (unwind-protect
                     (if (and
                          (eq (process-status process) 'exit)
                          (zerop (process-exit-status process))
                          (buffer-live-p out-buffer))

                         (condition-case parse-err
                             (when-let*
                                 ((description
                                   (with-current-buffer out-buffer
                                     (lv-k8s-doc--parse-description))))

                               (puthash key description lv-k8s-doc--description-cache)

                               ;; Refresh Eldoc only if the user is still on the
                               ;; same target in the original buffer.
                               (when (buffer-live-p source-buffer)
                                 (with-current-buffer source-buffer
                                   (when (and
                                          (bound-and-true-p lv-k8s-mode)
                                          (bound-and-true-p eldoc-mode)
                                          (equal
                                           (lv-k8s-doc--target-at-point)
                                           (list target version)))
                                     (eldoc-print-current-symbol-info)))))

                           (error
                            (display-warning
                             'lv-k8s-doc
                             (error-message-string parse-err)
                             :warning)))

                       (display-warning
                        'lv-k8s-doc
                        (format "kubectl explain failed for %s: %s"
                                target
                                (if (buffer-live-p err-buffer)
                                    (with-current-buffer err-buffer
                                      (string-trim (buffer-string)))
                                  "Process failed"))
                        :warning))

                   ;; Always clean up temporary process buffers.
                   (dolist (buf (list out-buffer err-buffer))
                     (when (buffer-live-p buf)
                       (kill-buffer buf)))))))

          (error
           (remhash key lv-k8s-doc--pending)

           (dolist (buf (list out-buffer err-buffer))
             (when (buffer-live-p buf)
               (kill-buffer buf)))

           (display-warning
            'lv-k8s-doc
            (error-message-string err)
            :warning)))))))

;;; Eldoc provider

(defun lv-k8s-doc-eldoc (callback &rest _ignored)
  "Provide Kubernetes field documentation through Eldoc.

CALLBACK receives a cached description when available."
  (when-let*
      ((target-info (lv-k8s-doc--target-at-point))
       (target (car target-info))
       (version (cadr target-info)))

    (let* ((context lv-k8s-doc--context)
           (key (list context version target))
           (description (gethash key lv-k8s-doc--description-cache)))

      (if description
          (progn
            (funcall callback
                     (format "%s: %s" target description)
                     :thing target
                     :face 'font-lock-doc-face)
            t)

        ;; Trigger an async fetch and return nil so Eldoc can update once cached.
        (lv-k8s-doc--fetch-description target version context)
        nil))))

;;; Interactive commands

;;;###autoload
(defun lv-k8s-doc-at-point ()
  "Display Kubernetes resource or field documentation at point."
  (interactive)
  (unless (derived-mode-p 'yaml-ts-mode)
    (user-error "This command requires yaml-ts-mode"))

  (if-let* ((target (lv-k8s-doc--target-at-point)))
      (lv-k8s-doc--explain (car target) (cadr target) lv-k8s-doc--context)
    (user-error "Cannot determine Kubernetes kind and apiVersion")))

(defun lv-k8s-doc-refresh ()
  "Refresh the currently displayed Kubernetes documentation."
  (interactive)
  (unless lv-k8s-doc--current-target
    (user-error "No Kubernetes documentation to refresh"))
  (lv-k8s-doc--explain
   lv-k8s-doc--current-target
   lv-k8s-doc--current-version
   lv-k8s-doc--current-context))

;;;###autoload
(defun lv-k8s-doc-eldoc-setup ()
  "Enable Kubernetes documentation through Eldoc."
  (when (executable-find lv-k8s-doc-command)
    ;; Allow `lv-k8s-doc--context' to be nil if no current context is set.
    (let ((context
           (condition-case nil
               (car (process-lines
                     lv-k8s-doc-command
                     "config" "current-context"))
             (error nil))))
      (setq-local lv-k8s-doc--context
                  (and context
                       (not (string-empty-p context))
                       context)))

    (add-hook 'eldoc-documentation-functions
              #'lv-k8s-doc-eldoc
              nil t)

    (eldoc-mode 1)))

;;;###autoload
(defun lv-k8s-doc-refresh-cache ()
  "Clear cached Kubernetes Eldoc descriptions."
  (interactive)
  (clrhash lv-k8s-doc--description-cache)
  (message "Kubernetes Eldoc description cache cleared"))

(provide 'lv-k8s-doc)
