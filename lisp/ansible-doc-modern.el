;;; ansible-doc-modern.el --- Ansible Doc -*- lexical-binding: t; -*-

;;; ansible-doc-modern.el --- Modern viewer for Ansible documentation -*- lexical-binding: t; -*-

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

(defcustom ansible-doc-modern-command "ansible-doc"
  "Path to the ansible-doc executable."
  :type 'string
  :group 'ansible-doc-modern)

(defface ansible-doc-modern-link
  '((t :inherit link :underline t))
  "Face for clickable Ansible module references."
  :group 'ansible-doc-modern)

(defvar ansible-doc-modern--module-cache nil
  "Cached alist of (fqcn . description).")

(defvar-local ansible-doc-modern--current-module nil
  "Currently displayed Ansible module in this buffer.")

(defvar-local ansible-doc-modern--history nil
  "List of previously viewed modules in this buffer.")

(defconst ansible-doc-modern--fqcn-regexp
  "\\<\\([a-z0-9_]+\\.[a-z0-9_]+\\.[a-z0-9_]+\\)\\>"
  "Regexp matching an Ansible Fully Qualified Collection Name (FQCN).")

(defconst ansible-doc-modern--short-name-regexp
  "\\<\\([a-z][a-z0-9_]*\\)\\>"
  "Regexp matching a candidate short Ansible module name.")

(defun ansible-doc-modern--colorize ()
  "Apply ANSI color sequences in the current buffer."
  (let ((inhibit-read-only t))
    (ansi-color-apply-on-region (point-min) (point-max))))

(defun ansible-doc-modern--list-modules ()
  "Return an alist of (fqcn . description), caching the result."
  (or ansible-doc-modern--module-cache
      (setq ansible-doc-modern--module-cache
            (mapcar
             (lambda (line)
               (when (string-match "^\\([^ ]+\\)\\s-+\\(.+\\)$" line)
                 (cons (match-string 1 line)
                       (match-string 2 line))))
             (split-string
              (shell-command-to-string
               (format "%s -t module -l" ansible-doc-modern-command))
              "\n" t)))))

(defun ansible-doc-modern--short-name-matches (short-name)
  "Return all cached FQCNs whose module leaf name equals SHORT-NAME."
  (let ((suffix (concat "." short-name))
        matches)
    (dolist (entry (ansible-doc-modern--list-modules) (nreverse matches))
      (let ((fqcn (car entry)))
        (when (string-suffix-p suffix fqcn)
          (push fqcn matches))))))

(defun ansible-doc-modern--resolve-target (name)
  "Resolve NAME (FQCN or short module name) to a target FQCN string or nil."
  (cond
   ((string-match-p "\\." name)
    name)
   (t
    (let ((matches (ansible-doc-modern--short-name-matches name)))
      (pcase (length matches)
        (0 nil)
        (1 (car matches))
        (_ (completing-read
            (format "Multiple modules match '%s': " name)
            matches nil t)))))))

(defun ansible-doc-modern--module-annotation (module)
  "Return annotation for MODULE using cached module list."
  (when-let* ((pair (assoc module ansible-doc-modern--module-cache)))
    (concat "  " (cdr pair))))

(defun ansible-doc-modern--read-module ()
  "Prompt for an Ansible module name with completion and annotations."
  (let* ((alist (ansible-doc-modern--list-modules))
         (modules (mapcar #'car alist)))
    (completing-read
     "Ansible module: "
     (lambda (string pred action)
       (if (eq action 'metadata)
           `(metadata
             (annotation-function . ansible-doc-modern--module-annotation))
         (complete-with-action action modules string pred))))))

(defun ansible-doc-modern--open-link (button)
  "Open documentation for the module reference stored on BUTTON."
  (let ((raw-target (button-get button 'ansible-module-ref))
        (current ansible-doc-modern--current-module))
    (when-let* ((target (and raw-target
                             (not (string-empty-p raw-target))
                             (ansible-doc-modern--resolve-target raw-target))))
      (when (and current (not (string= current target)))
        (push current ansible-doc-modern--history))
      (ansible-doc-modern target))))

(defun ansible-doc-modern-back ()
  "Return to the previously viewed module in history."
  (interactive)
  (if-let* ((prev (pop ansible-doc-modern--history)))
      (ansible-doc-modern prev t)
    (user-error "No previous Ansible module in history")))

(defun ansible-doc-modern--in-header-line-p (pos)
  "Return non-nil if POS lies on the initial `Running: ...' line."
  (save-excursion
    (goto-char pos)
    (and (= (line-number-at-pos) 1)
         (looking-at-p "Running:"))))

(defun ansible-doc-modern--make-module-button (start end module-ref)
  "Turn region from START to END into a button for MODULE-REF."
  (make-text-button
   start end
   'ansible-module-ref module-ref
   'action #'ansible-doc-modern--open-link
   'follow-link t
   'face 'ansible-doc-modern-link
   'help-echo (format "Open docs for %s (RET or click)" module-ref)))

(defun ansible-doc-modern--linkify ()
  "Turn FQCN and known short Ansible module names into interactive buttons."
  (let ((inhibit-read-only t))
    ;; 1. Eerst volledige FQCN's (namespace.collection.module) omzetten.
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward ansible-doc-modern--fqcn-regexp nil t)
        (let* ((start (match-beginning 1))
               (end (match-end 1))
               (fqcn (match-string-no-properties 1)))
          (unless (ansible-doc-modern--in-header-line-p start)
            (ansible-doc-modern--make-module-button start end fqcn)))))
    ;; 2. Daarna bekende korte modulenames omzetten indien nog geen button.
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward ansible-doc-modern--short-name-regexp nil t)
        (let* ((start (match-beginning 1))
               (end (match-end 1))
               (short-name (match-string-no-properties 1)))
          (when (and (not (ansible-doc-modern--in-header-line-p start))
                     (not (button-at start))
                     (ansible-doc-modern--short-name-matches short-name))
            (ansible-doc-modern--make-module-button start end short-name)))))))

(defvar-keymap ansible-doc-modern-mode-map
  :doc "Keymap for `ansible-doc-modern-mode'."
  :parent special-mode-map
  "n" #'forward-button
  "p" #'backward-button
  "l" #'ansible-doc-modern-back
  "[" #'ansible-doc-modern-back)

(define-derived-mode ansible-doc-modern-mode special-mode "Ansible-Doc"
  "Major mode for viewing Ansible documentation."
  :keymap ansible-doc-modern-mode-map
  (setq buffer-read-only t)
  (setq truncate-lines nil))

;;;###autoload
(defun ansible-doc-modern (module &optional no-record)
  "Show documentation for MODULE.
When NO-RECORD is non-nil, do not push the previous module onto history."
  (interactive (list (ansible-doc-modern--read-module)))
  (let* ((buf (get-buffer-create "*Ansible Doc*"))
         (cmd (list "env" "PAGER=cat" "ANSIBLE_NOCOLOR=0" "ANSIBLE_FORCE_COLOR=1"
                    ansible-doc-modern-command module)))
    (with-current-buffer buf
      (let ((prev-module ansible-doc-modern--current-module)
            (prev-history ansible-doc-modern--history)
            (inhibit-read-only t))
        (ansible-doc-modern-mode)
        (setq ansible-doc-modern--history prev-history)
        (when (and (not no-record)
                   prev-module
                   (not (string= prev-module module)))
          (push prev-module ansible-doc-modern--history))
        (setq ansible-doc-modern--current-module module)
        (erase-buffer)
        (insert (format "Running: %s %s\n\n"
                        ansible-doc-modern-command module)))
      (display-buffer buf))
    (make-process
     :name "ansible-doc-modern"
     :buffer buf
     :command cmd
     :sentinel
     (lambda (proc _event)
       (when (eq (process-status proc) 'exit)
         (when-let* ((pbuf (process-buffer proc)))
           (when (buffer-live-p pbuf)
             (with-current-buffer pbuf
               (ansible-doc-modern--colorize)
               (ansible-doc-modern--linkify)
               (goto-char (point-min))))))))))

(provide 'ansible-doc-modern)
;;; ansible-doc-modern.el ends here


