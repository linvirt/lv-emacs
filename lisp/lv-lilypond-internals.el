;;; lv-lilypond-internals.el --- LilyPond internals -*- lexical-binding: t; -*-

;;; Commentary:
;; Access LilyPond contexts, grobs, interfaces, properties, and subproperties
;; through the local GNU Info manual (`lilypond-internals').
;;
;; No static lists of LilyPond grobs or properties are maintained.

;;; Code:

(require 'info)
(require 'cl-lib)
(require 'subr-x)

;; Dynamically bound by the GNU Info completion machinery.
(defvar Info-complete-menu-buffer)
(defvar Info-complete-nodes)

;;; Customization

(defgroup lv-lilypond-internals nil
  "LilyPond internals documentation."
  :group 'languages
  :prefix "lv-lilypond-internals-")

(defcustom lv-lilypond-internals-info-file "lilypond-internals"
  "GNU Info manual containing LilyPond internals."
  :type 'string
  :group 'lv-lilypond-internals)

;;; Caches

(defvar lv-lilypond-internals--contexts-cache nil
  "Cached list of LilyPond context names.")

(defvar lv-lilypond-internals--grobs-cache nil
  "Cached list of LilyPond grob names.")

(defvar lv-lilypond-internals--info-cache
  (make-hash-table :test #'equal)
  "Cache mapping grob names to their raw Info node text.")

(defvar lv-lilypond-internals--properties-cache
  (make-hash-table :test #'equal)
  "Cache mapping grob names to parsed property plists.")

(defvar lv-lilypond-internals--grob-interfaces-cache
  (make-hash-table :test #'equal)
  "Cache mapping grob names to lists of supported interface names.")

(defvar lv-lilypond-internals--interface-cache
  (make-hash-table :test #'equal)
  "Cache mapping interface names to parsed `details' subproperty plists.")

(defvar lv-lilypond-internals--subproperties-cache
  (make-hash-table :test #'equal)
  "Cache mapping `(GROB . PROPERTY)' to resolved subproperty plists.")

;;; Internal helpers

(defun lv-lilypond-internals--with-node (node fn)
  "Visit Info NODE in `lv-lilypond-internals-info-file' and call FN.
FN is called in a temporary Info buffer with no arguments."
  (with-temp-buffer
    (Info-mode)
    (Info-find-node lv-lilypond-internals-info-file node)
    (funcall fn)))

(defun lv-lilypond-internals--normalize-text (text)
  "Collapse line breaks and surrounding whitespace in TEXT."
  (when text
    (let ((lines (mapcar #'string-trim
                         (split-string (string-trim text) "\n"))))
      (string-trim (string-join lines " ")))))

(defun lv-lilypond-internals--parse-property (name type body)
  "Parse property NAME of TYPE with raw BODY into a metadata plist."
  (let* ((parts (split-string (string-trim body) "\n[ \t]*\n" t))
         (default (car parts))
         (description (string-join (cdr parts) "\n\n")))
    (list :name name
          :type type
          :default (lv-lilypond-internals--normalize-text default)
          :description (lv-lilypond-internals--normalize-text description))))

(defun lv-lilypond-internals--parse-grob-properties (grob)
  "Extract and parse `Standard settings' properties for GROB from Info."
  (let ((documentation (lv-lilypond-internals-grob-info grob))
        (property-regexp "^     ‘\\([^’]+\\)’ (\\([^)]*\\)):")
        (properties nil))
    (with-temp-buffer
      (insert documentation)
      (goto-char (point-min))
      (when (search-forward "Standard settings:" nil t)
        (while (re-search-forward property-regexp nil t)
          (let* ((name (match-string-no-properties 1))
                 (type (match-string-no-properties 2))
                 (body-start (point))
                 (body-end (save-excursion
                             (if (re-search-forward property-regexp nil t)
                                 (match-beginning 0)
                               (point-max))))
                 (body (buffer-substring-no-properties body-start body-end)))
            (push (lv-lilypond-internals--parse-property name type body)
                  properties)
            (goto-char body-end)))))
    (nreverse properties)))

(defun lv-lilypond-internals--parse-grob-interfaces (text)
  "Extract deduplicated interface names supported by grob in TEXT."
  (with-temp-buffer
    (insert text)
    (goto-char (point-min))
    (when (search-forward
           "This object supports the following interface(s):"
           nil t)
      (let* ((start (point))
             (end (save-excursion
                    (if (search-forward "This object is of class" nil t)
                        (match-beginning 0)
                      (point-max))))
             (interfaces nil))
        (goto-char start)
        (while (re-search-forward "\\*note[ \t\n]+\\([^:\n]+\\)::" end t)
          (push (match-string-no-properties 1) interfaces))
        (nreverse (delete-dups interfaces))))))

(defun lv-lilypond-internals--parse-interface-details (text)
  "Extract `details' parameters and descriptions from interface TEXT."
  (let ((parameters nil))
    (with-temp-buffer
      (insert text)
      (goto-char (point-min))
      (when (re-search-forward
             "The following properties may be set in the ‘details’ list\\."
             nil t)
        (let ((section-end (save-excursion
                             (if (re-search-forward "^User-settable properties:"
                                                    nil t)
                                 (match-beginning 0)
                               (point-max)))))
          (while (re-search-forward "^‘\\([^’]+\\)’[ \t]*$" section-end t)
            (let* ((name (match-string-no-properties 1))
                   (desc-start (point))
                   (desc-end (save-excursion
                               (if (re-search-forward "^‘[^’]+’[ \t]*$"
                                                      section-end t)
                                   (match-beginning 0)
                                 section-end)))
                   (description (buffer-substring-no-properties
                                 desc-start desc-end)))
              (push (list :name name
                          :description
                          (lv-lilypond-internals--normalize-text description))
                    parameters)
              (goto-char desc-end))))))
    (nreverse parameters)))

;;; Public API

;;;###autoload
(defun lv-lilypond-internals-clear-cache ()
  "Clear all cached LilyPond internals information."
  (interactive)
  (setq lv-lilypond-internals--contexts-cache nil
        lv-lilypond-internals--grobs-cache nil)
  (clrhash lv-lilypond-internals--info-cache)
  (clrhash lv-lilypond-internals--properties-cache)
  (clrhash lv-lilypond-internals--grob-interfaces-cache)
  (clrhash lv-lilypond-internals--interface-cache)
  (clrhash lv-lilypond-internals--subproperties-cache))

;;;###autoload
(defun lv-lilypond-internals-contexts (&optional refresh)
  "Return LilyPond context names from the local Info manual.
With REFRESH non-nil, rebuild the context cache."
  (when refresh
    (setq lv-lilypond-internals--contexts-cache nil))
  (or lv-lilypond-internals--contexts-cache
      (lv-lilypond-internals--with-node
       "Contexts"
       (lambda ()
         (let* ((Info-complete-menu-buffer (current-buffer))
                (Info-complete-nodes nil)
                (contexts (all-completions "" #'Info-complete-menu-item)))
           (setq lv-lilypond-internals--contexts-cache
                 (sort (delete-dups contexts) #'string-lessp)))))))

;;;###autoload
(defun lv-lilypond-internals-grobs (&optional refresh)
  "Return all LilyPond grobs from the local Info manual.
With REFRESH non-nil, rebuild the grob cache."
  (when refresh
    (setq lv-lilypond-internals--grobs-cache nil))
  (or lv-lilypond-internals--grobs-cache
      (lv-lilypond-internals--with-node
       "All layout objects"
       (lambda ()
         (let* ((Info-complete-menu-buffer (current-buffer))
                (Info-complete-nodes nil)
                (grobs (all-completions "" #'Info-complete-menu-item)))
           (setq lv-lilypond-internals--grobs-cache
                 (sort (delete-dups grobs) #'string-lessp)))))))

(defun lv-lilypond-internals-grob-info (grob)
  "Return the raw GNU Info documentation text for LilyPond GROB."
  (unless (stringp grob)
    (signal 'wrong-type-argument (list 'stringp grob)))
  (or (gethash grob lv-lilypond-internals--info-cache)
      (let ((description
             (lv-lilypond-internals--with-node
              grob
              (lambda ()
                (string-trim
                 (buffer-substring-no-properties (point-min) (point-max)))))))
        (puthash grob description lv-lilypond-internals--info-cache)
        description)))

;;;###autoload
(defun lv-lilypond-internals-grob-properties (grob &optional refresh)
  "Return cached property metadata plists for LilyPond GROB.
With REFRESH non-nil, rebuild the property cache and raw Info cache for GROB."
  (unless (stringp grob)
    (signal 'wrong-type-argument (list 'stringp grob)))
  (when refresh
    (remhash grob lv-lilypond-internals--properties-cache)
    (remhash grob lv-lilypond-internals--info-cache))
  (let ((cached (gethash grob lv-lilypond-internals--properties-cache 'not-found)))
    (if (not (eq cached 'not-found))
        cached
      (let ((properties (lv-lilypond-internals--parse-grob-properties grob)))
        (puthash grob properties lv-lilypond-internals--properties-cache)
        properties))))

;;;###autoload
(defun lv-lilypond-internals-grob-interfaces (grob &optional refresh)
  "Return supported interface names for LilyPond GROB.
With REFRESH non-nil, rebuild the interface cache for GROB."
  (unless (stringp grob)
    (signal 'wrong-type-argument (list 'stringp grob)))
  (when refresh
    (remhash grob lv-lilypond-internals--grob-interfaces-cache))
  (let ((cached (gethash grob lv-lilypond-internals--grob-interfaces-cache
                         'not-found)))
    (if (not (eq cached 'not-found))
        cached
      (let ((interfaces
             (lv-lilypond-internals--parse-grob-interfaces
              (lv-lilypond-internals-grob-info grob))))
        (puthash grob interfaces lv-lilypond-internals--grob-interfaces-cache)
        interfaces))))

(defun lv-lilypond-internals-grob-property (grob property)
  "Return metadata plist for PROPERTY belonging to LilyPond GROB, or nil."
  (cl-find-if (lambda (entry)
                (equal (plist-get entry :name) property))
              (lv-lilypond-internals-grob-properties grob)))

;;;###autoload
(defun lv-lilypond-internals-interface-details (interface &optional refresh)
  "Return `details' parameters documented for INTERFACE.
With REFRESH non-nil, rebuild the cache for INTERFACE."
  (unless (stringp interface)
    (signal 'wrong-type-argument (list 'stringp interface)))
  (when refresh
    (remhash interface lv-lilypond-internals--interface-cache))
  (let ((cached (gethash interface lv-lilypond-internals--interface-cache
                         'not-found)))
    (if (not (eq cached 'not-found))
        cached
      (let ((details
             (lv-lilypond-internals--with-node
              interface
              (lambda ()
                (lv-lilypond-internals--parse-interface-details
                 (buffer-substring-no-properties
                  (point-min) (point-max)))))))
        (puthash interface details lv-lilypond-internals--interface-cache)
        details))))

;;;###autoload
(defun lv-lilypond-internals-grob-subproperties (grob property &optional refresh)
  "Return subproperties of PROPERTY belonging to LilyPond GROB.
Currently subproperties are resolved for `details' via GROB's interfaces.
With REFRESH non-nil, rebuild the cache for `(GROB . PROPERTY)'."
  (unless (stringp grob)
    (signal 'wrong-type-argument (list 'stringp grob)))
  (unless (stringp property)
    (signal 'wrong-type-argument (list 'stringp property)))
  (let* ((key (cons grob property))
         (cached (unless refresh
                   (gethash key lv-lilypond-internals--subproperties-cache
                            'not-found))))
    (when refresh
      (remhash key lv-lilypond-internals--subproperties-cache))
    (if (and cached (not (eq cached 'not-found)))
        cached
      (let ((result nil)
            (seen (make-hash-table :test #'equal)))
        (when (equal property "details")
          (dolist (interface (lv-lilypond-internals-grob-interfaces grob))
            (dolist (entry (lv-lilypond-internals-interface-details interface))
              (let ((name (plist-get entry :name)))
                (unless (gethash name seen)
                  (puthash name t seen)
                  (push entry result))))))
        (setq result (nreverse result))
        (puthash key result lv-lilypond-internals--subproperties-cache)
        result))))

(provide 'lv-lilypond-internals)

;;; lv-lilypond-internals.el ends here
