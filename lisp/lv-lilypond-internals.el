;;; lv-lilypond-internals.el --- LilyPond internals -*- lexical-binding: t; -*-

;;; Commentary:
;; Access LilyPond grobs and their properties through GNU Info.
;;
;; This library provides:
;;
;; - Dynamic discovery of LilyPond grobs.
;; - Retrieval of grob documentation.
;; - Extraction of grob properties and metadata.
;; - Caching of grobs, documentation and properties.
;;
;; No static lists of LilyPond grobs or properties are maintained.

;;; Code:

(require 'info)
(require 'cl-lib)
(require 'subr-x)

;; Variables used dynamically by the GNU Info completion machinery.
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

(defvar lv-lilypond-internals--grobs-cache nil
  "Cached list of LilyPond grob names.")

(defvar lv-lilypond-internals--info-cache
  (make-hash-table :test #'equal)
  "Cache mapping grob names to their Info documentation.")

(defvar lv-lilypond-internals--properties-cache
  (make-hash-table :test #'equal)
  "Cache mapping grob names to their property metadata.")

(defvar lv-lilypond-internals--contexts-cache nil
  "Cached list of LilyPond context names.")

(defvar lv-lilypond-internals--interface-cache
  (make-hash-table :test #'equal)
  "Cache mapping interface names to their details parameters.")

(defvar lv-lilypond-internals--grob-interfaces-cache
  (make-hash-table :test #'equal)
  "Cache mapping grob names to their supported interfaces.")

(defvar lv-lilypond-internals--subproperties-cache
  (make-hash-table :test #'equal)
  "Cache mapping (GROB . PROPERTY) to subproperty metadata.")

;;; Cache management

;;;###autoload
(defun lv-lilypond-internals-clear-cache ()
  "Clear all cached LilyPond internals information."
  (interactive)

  (setq lv-lilypond-internals--grobs-cache nil)
  (setq lv-lilypond-internals--contexts-cache nil)
  
  (clrhash lv-lilypond-internals--subproperties-cache)
  (clrhash lv-lilypond-internals--grob-interfaces-cache)
  (clrhash lv-lilypond-internals--info-cache)
  (clrhash lv-lilypond-internals--interface-cache)
  (clrhash lv-lilypond-internals--properties-cache))

;;; Context Function

;;;###autoload
(defun lv-lilypond-internals-contexts (&optional refresh)
  "Return LilyPond context names from the local Info manual.
With REFRESH non-nil, rebuild the context cache."
  (when refresh
    (setq lv-lilypond-internals--contexts-cache nil))

  (or lv-lilypond-internals--contexts-cache
      (with-temp-buffer
        (Info-mode)
        (Info-find-node
         lv-lilypond-internals-info-file
         "Contexts")

        (let* ((Info-complete-menu-buffer (current-buffer))
               (Info-complete-nodes nil)
               (contexts
                (all-completions
                 ""
                 #'Info-complete-menu-item)))

          (setq lv-lilypond-internals--contexts-cache
                (sort (delete-dups contexts)
                      #'string-lessp))))))

;;; Grob discovery

;;;###autoload
(defun lv-lilypond-internals-grobs (&optional refresh)
  "Return all LilyPond grobs from the local Info manual.
With REFRESH non-nil, rebuild the cache."

  (when refresh
    (lv-lilypond-internals-clear-cache))

  (or lv-lilypond-internals--grobs-cache

      (with-temp-buffer
        (Info-mode)

        (Info-find-node
         lv-lilypond-internals-info-file
         "All layout objects")

        (let* ((Info-complete-menu-buffer (current-buffer))
               (Info-complete-nodes nil)

               (grobs
                (all-completions
                 ""
                 #'Info-complete-menu-item)))

          (setq lv-lilypond-internals--grobs-cache
                (sort
                 (delete-dups grobs)
                 #'string-lessp))))))


;;; Grob documentation

(defun lv-lilypond-internals-grob-info (grob)
  "Return the GNU Info documentation for LilyPond GROB."

  (unless (stringp grob)
    (signal 'wrong-type-argument
            (list 'stringp grob)))

  (or
   (gethash grob lv-lilypond-internals--info-cache)

   (with-temp-buffer
     (Info-mode)

     (Info-find-node
      lv-lilypond-internals-info-file
      grob)

     (let ((description
            (string-trim
             (buffer-substring-no-properties
              (point-min)
              (point-max)))))

       (puthash
        grob
        description
        lv-lilypond-internals--info-cache)

       description))))


;;; Property parsing helpers
(defun lv-lilypond-internals--normalize-text (text)
  "Normalize indentation and whitespace in TEXT."

  (when text
    (let ((lines
           (split-string
            (string-trim text)
            "\n")))

      (string-trim
       (mapconcat
        #'identity
        (mapcar
         (lambda (line)
           (string-trim line))
         lines)
        " ")))))


(defun lv-lilypond-internals--parse-property (name type body)
  "Parse property NAME with TYPE and BODY.
Return a plist containing the property metadata."

  (let* ((body (string-trim body))

         (parts
          (split-string
           body
           "\n[ \t]*\n"
           t))

         (default
          (car parts))

         (description
          (mapconcat
           #'identity
           (cdr parts)
           "\n\n")))

    (list
     :name name
     :type type

     :default
     (lv-lilypond-internals--normalize-text
      default)

     :description
     (lv-lilypond-internals--normalize-text
      description))))


;;; Property extraction

(defun lv-lilypond-internals--parse-grob-properties (grob)
  "Parse property metadata for LilyPond GROB from GNU Info."

  (let ((documentation
         (lv-lilypond-internals-grob-info grob))

        (properties nil)

        (property-regexp
         "^     ‘\\([^’]+\\)’ (\\([^)]*\\)):"))

    (with-temp-buffer
      (insert documentation)
      (goto-char (point-min))

      (when (search-forward "Standard settings:" nil t)

        (while (re-search-forward property-regexp nil t)

          (let* ((name
                  (match-string-no-properties 1))

                 (type
                  (match-string-no-properties 2))

                 (body-start
                  (point))

                 (body-end
                  (save-excursion
                    (if (re-search-forward
                         property-regexp nil t)
                        (match-beginning 0)
                      (point-max))))

                 (body
                  (buffer-substring-no-properties
                   body-start
                   body-end)))

            (push
             (lv-lilypond-internals--parse-property
              name type body)
             properties)

            (goto-char body-end)))))

    (nreverse properties)))

(defun lv-lilypond-internals--parse-grob-interfaces (text)
  "Extract supported interface names from grob documentation TEXT."
  (with-temp-buffer
    (insert text)
    (goto-char (point-min))

    (when (search-forward
           "This object supports the following interface(s):"
           nil t)

      (let* ((start (point))
             (end
              (save-excursion
                (if (search-forward
                     "This object is of class"
                     nil t)
                    (match-beginning 0)
                  (point-max))))
             (section
              (buffer-substring-no-properties start end))
             (interfaces nil))

        (with-temp-buffer
          (insert section)
          (goto-char (point-min))

          (while (re-search-forward
                  "\\*note[ \t\n]+\\([^:\n]+\\)::"
                  nil t)
            (push (match-string-no-properties 1)
                  interfaces)))

        (nreverse (delete-dups interfaces))))))

;;; Public property API

;;;###autoload
(defun lv-lilypond-internals-grob-properties (grob &optional refresh)
  "Return cached property metadata for LilyPond GROB.
With REFRESH non-nil, rebuild the property cache for GROB."

  (unless (stringp grob)
    (signal 'wrong-type-argument
            (list 'stringp grob)))

  (when refresh
    (remhash
     grob
     lv-lilypond-internals--properties-cache)

    ;; Also refresh the underlying documentation.
    (remhash
     grob
     lv-lilypond-internals--info-cache))

  (let ((cached
         (gethash
          grob
          lv-lilypond-internals--properties-cache
          'not-found)))

    (if (not (eq cached 'not-found))
        cached

      (let ((properties
             (lv-lilypond-internals--parse-grob-properties
              grob)))

        (puthash
         grob
         properties
         lv-lilypond-internals--properties-cache)

        properties))))

;;;###autoload
(defun lv-lilypond-internals-grob-interfaces
    (grob &optional refresh)
  "Return supported interfaces for LilyPond GROB.
With REFRESH non-nil, rebuild the cache for GROB."
  (when refresh
    (remhash grob
             lv-lilypond-internals--grob-interfaces-cache))

  (let ((cached
         (gethash grob
                  lv-lilypond-internals--grob-interfaces-cache
                  'not-found)))

    (if (not (eq cached 'not-found))
        cached

      (let ((interfaces
             (lv-lilypond-internals--parse-grob-interfaces
              (lv-lilypond-internals-grob-info grob))))

        (puthash grob interfaces
                 lv-lilypond-internals--grob-interfaces-cache)

        interfaces))))

;;; Property lookup

(defun lv-lilypond-internals-grob-property (grob property)
  "Return metadata for PROPERTY belonging to LilyPond GROB."

  (cl-find-if
   (lambda (entry)
     (equal
      (plist-get entry :name)
      property))

   (lv-lilypond-internals-grob-properties grob)))

(defun lv-lilypond-internals--parse-interface-details (text)
  "Extract details parameters and descriptions from Info TEXT."
  (let ((parameters nil))

    (with-temp-buffer
      (insert text)
      (goto-char (point-min))

      (when (re-search-forward
             "The following properties may be set in the ‘details’ list\\."
             nil t)

        (let ((section-end
               (save-excursion
                 (if (re-search-forward
                      "^User-settable properties:"
                      nil t)
                     (match-beginning 0)
                   (point-max)))))

          (while
              (re-search-forward
               "^‘\\([^’]+\\)’[ \t]*$"
               section-end t)

            (let* ((name
                    (match-string-no-properties 1))

                   (description-start
                    (point))

                   (description-end
                    (save-excursion
                      (if (re-search-forward
                           "^‘[^’]+’[ \t]*$"
                           section-end t)
                          (match-beginning 0)
                        section-end)))

                   (description
                    (buffer-substring-no-properties
                     description-start
                     description-end)))

              (push
               (list
                :name name
                :description
                (lv-lilypond-internals--normalize-text
                 description))
               parameters)

              (goto-char description-end))))))

    (nreverse parameters)))

;;;###autoload
(defun lv-lilypond-internals-interface-details
    (interface &optional refresh)
  "Return details parameters documented for INTERFACE.
With REFRESH non-nil, rebuild the cache for INTERFACE."
  (when refresh
    (remhash interface
             lv-lilypond-internals--interface-cache))

  (let ((cached
         (gethash interface
                  lv-lilypond-internals--interface-cache
                  'not-found)))

    (if (not (eq cached 'not-found))
        cached

      (let ((details
             (with-temp-buffer
               (Info-mode)
               (Info-find-node
                lv-lilypond-internals-info-file
                interface)

               (lv-lilypond-internals--parse-interface-details
                (buffer-substring-no-properties
                 (point-min)
                 (point-max))))))

        (puthash interface details
                 lv-lilypond-internals--interface-cache)

        details))))

;;;###autoload
(defun lv-lilypond-internals-grob-subproperties
    (grob property &optional refresh)
  "Return subproperties of PROPERTY belonging to LilyPond GROB.
With REFRESH non-nil, rebuild the cache for this combination.

Subproperties are discovered through the interfaces supported
by GROB.  Each result is a plist containing :name and
:description."

  (let* ((key (cons grob property))
         (cached
          (gethash key
                   lv-lilypond-internals--subproperties-cache
                   'not-found)))

    (when refresh
      (remhash key lv-lilypond-internals--subproperties-cache)
      (setq cached 'not-found))

    (if (not (eq cached 'not-found))
        cached

      (let ((result nil)
            (seen (make-hash-table :test #'equal)))

        (dolist (interface
                 (lv-lilypond-internals-grob-interfaces grob))

          ;; The current interface parser extracts details parameters.
          (when (equal property "details")

            (dolist (entry
                     (lv-lilypond-internals-interface-details
                      interface))

              (let ((name (plist-get entry :name)))

                (unless (gethash name seen)
                  (puthash name t seen)
                  (push entry result))))))

        (setq result (nreverse result))

        (puthash key result
                 lv-lilypond-internals--subproperties-cache)

        result))))

(provide 'lv-lilypond-internals)

;;; lv-lilypond-internals.el ends here
