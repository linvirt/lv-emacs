;;; lv-ansible-doc.el --- Modern viewer for Ansible documentation -*- lexical-binding: t; -*-

;;; Commentary:
;; Interactive viewer for `ansible-doc' output in Emacs with Vertico/Marginalia
;; completion, clickable module links (FQCN and short names), keyboard
;; navigation between links, and back-navigation history.

;;; Code:

(require 'ansi-color)
(require 'button)
(require 'subr-x)

(defgroup ansible-doc-modern nil
  "Modern viewer for Ansible documentation."
  :group 'tools)

(defcustom lv-ansible-doc-command "ansible-doc"
  "Path to the ansible-doc executable."
  :type 'string
  :group 'lv-ansible-doc)

(defface lv-ansible-doc-link
  '((t :inherit link :underline t))
  "Face for clickable Ansible module references."
  :group 'lv-ansible-doc)

(defvar lv-ansible-doc--module-cache nil
  "Cached alist of (fqcn . description).")

(defvar-local lv-ansible-doc--current-module nil
  "Currently displayed Ansible module in this buffer.")

(defvar-local lv-ansible-doc--history nil
  "List of previously viewed modules in this buffer.")

(defconst lv-ansible-doc--fqcn-regexp
  "\\<\\([a-z0-9_]+\\.[a-z0-9_]+\\.[a-z0-9_]+\\)\\>"
  "Regexp matching an Ansible Fully Qualified Collection Name (FQCN).")

(defconst lv-ansible-doc--short-name-regexp
  "\\<\\([a-z][a-z0-9_]*\\)\\>"
  "Regexp matching a candidate short Ansible module name.")

(defun lv-ansible-doc--colorize ()
  "Apply ANSI color sequences in the current buffer."
  (let ((inhibit-read-only t))
    (ansi-color-apply-on-region (point-min) (point-max))))

(defun lv-ansible-doc--list-modules ()
  "Return an alist of (fqcn . description), caching the result."
  (or lv-ansible-doc--module-cache
      (setq lv-ansible-doc--module-cache
            (mapcar
             (lambda (line)
               (when (string-match "^\\([^ ]+\\)\\s-+\\(.+\\)$" line)
                 (cons (match-string 1 line)
                       (match-string 2 line))))
             (split-string
              (shell-command-to-string
               (format "%s -t module -l" lv-ansible-doc-command))
              "\n" t)))))

(defun lv-ansible-doc--short-name-matches (short-name)
  "Return all cached FQCNs whose module leaf name equals SHORT-NAME."
  (let ((suffix (concat "." short-name))
        matches)
    (dolist (entry (lv-ansible-doc--list-modules) (nreverse matches))
      (let ((fqcn (car entry)))
        (when (string-suffix-p suffix fqcn)
          (push fqcn matches))))))

(defun lv-ansible-doc--resolve-target (name)
  "Resolve NAME (FQCN or short module name) to a target FQCN string or nil."
  (cond
   ((string-match-p "\\." name)
    name)
   (t
    (let ((matches (lv-ansible-doc--short-name-matches name)))
      (pcase (length matches)
        (0 nil)
        (1 (car matches))
        (_ (completing-read
            (format "Multiple modules match '%s': " name)
            matches nil t)))))))

(defun lv-ansible-doc--module-annotation (module)
  "Return annotation for MODULE using cached module list."
  (when-let* ((pair (assoc module lv-ansible-doc--module-cache)))
    (concat "  " (cdr pair))))

(defun lv-ansible-doc--read-module ()
  "Prompt for an Ansible module name with completion and annotations."
  (let* ((alist (lv-ansible-doc--list-modules))
         (modules (mapcar #'car alist)))
    (completing-read
     "Ansible module: "
     (lambda (string pred action)
       (if (eq action 'metadata)
           `(metadata
             (annotation-function . lv-ansible-doc--module-annotation))
         (complete-with-action action modules string pred))))))

(defun lv-ansible-doc--open-link (button)
  "Open documentation for the module reference stored on BUTTON."
  (when-let* ((raw-target
               (button-get button 'ansible-module-ref))
              (target
               (lv-ansible-doc--resolve-target raw-target)))
    (lv-ansible-doc target)))

(defun lv-ansible-doc-back ()
  "Return to the previously viewed module in history."
  (interactive)
  (if-let* ((prev (pop lv-ansible-doc--history)))
      (lv-ansible-doc prev t)
    (user-error "No previous Ansible module in history")))

(defun lv-ansible-doc--in-header-line-p (pos)
  "Return non-nil if POS lies on the initial `Running: ...' line."
  (save-excursion
    (goto-char pos)
    (and (= (line-number-at-pos) 1)
         (looking-at-p "Running:"))))

(defun lv-ansible-doc--make-module-button (start end module-ref)
  "Turn region from START to END into a button for MODULE-REF."
  (make-text-button
   start end
   'ansible-module-ref module-ref
   'action #'lv-ansible-doc--open-link
   'follow-link t
   'face 'lv-ansible-doc-link
   'help-echo (format "Open docs for %s (RET or click)" module-ref)))

(defun lv-ansible-doc--linkify ()
  "Turn FQCN and known short Ansible module names into interactive buttons."
  (let ((inhibit-read-only t))
    ;; 1. Eerst volledige FQCN's (namespace.collection.module) omzetten.
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward lv-ansible-doc--fqcn-regexp nil t)
        (let* ((start (match-beginning 1))
               (end (match-end 1))
               (fqcn (match-string-no-properties 1)))
          (unless (lv-ansible-doc--in-header-line-p start)
            (lv-ansible-doc--make-module-button start end fqcn)))))
    ;; 2. Daarna bekende korte modulenames omzetten indien nog geen button.
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward lv-ansible-doc--short-name-regexp nil t)
        (let* ((start (match-beginning 1))
               (end (match-end 1))
               (short-name (match-string-no-properties 1)))
          (when (and (not (lv-ansible-doc--in-header-line-p start))
                     (not (button-at start))
                     (lv-ansible-doc--short-name-matches short-name))
            (lv-ansible-doc--make-module-button start end short-name)))))))

(defvar-keymap lv-ansible-doc-mode-map
  :doc "Keymap for `lv-ansible-doc-mode'."
  :parent special-mode-map
  "n" #'forward-button
  "p" #'backward-button
  "l" #'lv-ansible-doc-back
  "[" #'lv-ansible-doc-back)

(define-derived-mode lv-ansible-doc-mode special-mode "Ansible-Doc"
  "Major mode for viewing Ansible documentation."
  :keymap lv-ansible-doc-mode-map
  (setq buffer-read-only t)
  (setq truncate-lines nil))

;;; Return Ansible module name at point
(defun lv-ansible-doc--module-at-point ()
  "Return the Ansible module name at point, or nil.

Recognise fully qualified collection names such as
`ansible.builtin.file' and short module names."
  (save-excursion
    (let ((chars "[:alnum:]_."))
      (skip-chars-backward chars)
      (let ((beg (point)))
        (skip-chars-forward chars)
        (let ((name (buffer-substring-no-properties
                     beg (point))))
          (when (and (not (string-empty-p name))
                     (string-match-p
                      "\\`[[:alpha:]_][[:alnum:]_.]*\\'"
                      name))
            name))))))

;;;###autoload
(defun lv-ansible-doc (module &optional no-record)
  "Show documentation for MODULE.
When NO-RECORD is non-nil, do not push the previous module onto history."
  (interactive (list (lv-ansible-doc--read-module)))
  (let* ((buf (get-buffer-create "*Ansible Doc*"))
         (cmd (list "env" "PAGER=cat" "ANSIBLE_NOCOLOR=0" "ANSIBLE_FORCE_COLOR=1"
                    lv-ansible-doc-command module)))
    (with-current-buffer buf
      (let ((prev-module lv-ansible-doc--current-module)
            (prev-history lv-ansible-doc--history)
            (inhibit-read-only t))
        (lv-ansible-doc-mode)
        (setq lv-ansible-doc--history prev-history)
        (when (and (not no-record)
                   prev-module
                   (not (string= prev-module module)))
          (push prev-module lv-ansible-doc--history))
        (setq lv-ansible-doc--current-module module)
        (erase-buffer)
        (insert (format "Running: %s %s\n\n"
                        lv-ansible-doc-command module)))
      (display-buffer buf))
    (make-process
     :name "lv-ansible-doc"
     :buffer buf
     :command cmd
     :sentinel
     (lambda (proc _event)
       (when (eq (process-status proc) 'exit)
         (when-let* ((pbuf (process-buffer proc)))
           (when (buffer-live-p pbuf)
             (with-current-buffer pbuf
               (lv-ansible-doc--colorize)
               (lv-ansible-doc--linkify)
               (goto-char (point-min))))))))))

;;;###autoload
(defun lv-ansible-doc-at-point ()
  "Display Ansible documentation for the module at point.

If no module is found, prompt for one interactively."
  (interactive)
  (let* ((name (lv-ansible-doc--module-at-point))
         (module (and name
                      (lv-ansible-doc--resolve-target name))))
    (if module
        (lv-ansible-doc module)
      (call-interactively #'lv-ansible-doc))))

(provide 'lv-ansible-doc)
;;; lv-ansible-doc.el ends here
