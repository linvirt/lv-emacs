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

;;; Cache management

;;;###autoload
(defun lv-lilypond-internals-clear-cache ()
  "Clear all cached LilyPond internals information."
  (interactive)

  (setq lv-lilypond-internals--grobs-cache nil)
  (setq lv-lilypond-internals--contexts-cache nil)

  (clrhash lv-lilypond-internals--info-cache)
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

;;; Property lookup

(defun lv-lilypond-internals-grob-property (grob property)
  "Return metadata for PROPERTY belonging to LilyPond GROB."

  (cl-find-if
   (lambda (entry)
     (equal
      (plist-get entry :name)
      property))

   (lv-lilypond-internals-grob-properties grob)))


(provide 'lv-lilypond-internals)

;;; lv-lilypond-internals.el ends here
