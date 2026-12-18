;;; lv-lilypond-internals-tests.el --- ERT tests for LilyPond internals -*- lexical-binding: t; -*-

;;; Commentary:
;; Integration and unit tests for `lv-lilypond-internals'.
;; Integration tests require the locally installed lilypond-internals Info manual.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'lv-lilypond-internals)

(ert-deftest lv-lilypond-internals-test-grob-discovery ()
  "Discover TimeSignature in the local Internals Reference."
  (let ((grobs (lv-lilypond-internals-grobs)))
    (should (listp grobs))
    (should (member "TimeSignature" grobs))
    (should (equal grobs (sort (copy-sequence grobs) #'string-lessp)))))

(ert-deftest lv-lilypond-internals-test-grob-info ()
  "Retrieve the TimeSignature documentation from GNU Info."
  (let ((text (lv-lilypond-internals-grob-info "TimeSignature")))
    (should (stringp text))
    (should (string-match-p "TimeSignature" text))
    (should (string-match-p "Standard settings:" text))
    (should (string-match-p "Time_signature_engraver" text))))

(ert-deftest lv-lilypond-internals-test-property-metadata ()
  "Extract name, type, default and description for a grob property."
  (let* ((properties (lv-lilypond-internals-grob-properties "TimeSignature"))
         (property (lv-lilypond-internals-grob-property
                    "TimeSignature" "denominator-style")))
    (should (listp properties))
    (should property)
    (should (equal (plist-get property :name) "denominator-style"))
    (should (equal (plist-get property :type) "symbol"))
    (should (string-match-p "default" (plist-get property :default)))
    (should (string-match-p "denominators" (plist-get property :description)))))

(ert-deftest lv-lilypond-internals-test-properties-cache ()
  "Parse a grob once and reuse its cached property metadata."
  (let ((lv-lilypond-internals--properties-cache
         (make-hash-table :test #'equal))
        (calls 0)
        (sample '((:name "example" :type "number"
                  :default "1" :description "Test property."))))
    (cl-letf (((symbol-function 'lv-lilypond-internals--parse-grob-properties)
               (lambda (_grob)
                 (cl-incf calls)
                 sample)))
      (should (equal (lv-lilypond-internals-grob-properties "TestGrob")
                     sample))
      (should (equal (lv-lilypond-internals-grob-properties "TestGrob")
                     sample))
      (should (= calls 1))
      (should (= (hash-table-count
                  lv-lilypond-internals--properties-cache) 1))
      (should (equal (lv-lilypond-internals-grob-properties "TestGrob" t)
                     sample))
      (should (= calls 2)))))

(ert-deftest lv-lilypond-internals-test-clear-cache ()
  "Clear grob, documentation and property caches together."
  (let ((lv-lilypond-internals--grobs-cache '("ExampleGrob"))
        (lv-lilypond-internals--info-cache
         (make-hash-table :test #'equal))
        (lv-lilypond-internals--properties-cache
         (make-hash-table :test #'equal)))
    (puthash "ExampleGrob" "Example documentation"
             lv-lilypond-internals--info-cache)
    (puthash "ExampleGrob" '((:name "example"))
             lv-lilypond-internals--properties-cache)
    (lv-lilypond-internals-clear-cache)
    (should-not lv-lilypond-internals--grobs-cache)
    (should (= 0 (hash-table-count lv-lilypond-internals--info-cache)))
    (should (= 0 (hash-table-count
                  lv-lilypond-internals--properties-cache)))))

(ert-deftest lv-lilypond-internals-test-context-discovery ()
  "Test discovery of LilyPond contexts from GNU Info."
  (let ((contexts (lv-lilypond-internals-contexts t)))
    (should (listp contexts))
    (should (member "Staff" contexts))
    (should (member "ChoirStaff" contexts))
    (should (equal contexts
                   (sort (copy-sequence contexts)
                         #'string-lessp)))))

(ert-deftest lv-lilypond-internals-test-context-cache ()
  "Test that context discovery uses cached results."
  (let ((lv-lilypond-internals--contexts-cache nil))

    ;; First call populates the cache.
    (let ((contexts (lv-lilypond-internals-contexts)))

      (should (member "Staff" contexts))

      ;; The second call must not access GNU Info.
      (cl-letf (((symbol-function 'Info-find-node)
                 (lambda (&rest _args)
                   (ert-fail "Info-find-node called despite cache"))))

        (should
         (equal contexts
                (lv-lilypond-internals-contexts)))))))

(ert-deftest lv-lilypond-internals-test-interface-details ()
  "Test extraction of details parameters from an Info interface."
  (let ((details
         (lv-lilypond-internals-interface-details
          "stem-interface" t)))

    (should (= (length details) 5))

    (dolist (name '("beamed-extreme-minimum-free-lengths"
                    "beamed-lengths"
                    "beamed-minimum-free-lengths"
                    "lengths"
                    "stem-shorten"))
      (should
       (cl-find-if
        (lambda (entry)
          (equal (plist-get entry :name) name))
        details)))))

(ert-deftest lv-lilypond-internals-test-interface-description ()
  "Test documentation for a details subproperty."
  (let* ((details
          (lv-lilypond-internals-interface-details
           "stem-interface"))
         (entry
          (cl-find-if
           (lambda (item)
             (equal (plist-get item :name)
                    "beamed-lengths"))
           details)))

    (should entry)
    (should
     (equal (plist-get entry :description)
            "List of stem lengths given beam multiplicity."))))

(ert-deftest lv-lilypond-internals-test-interface-cache ()
  "Test that interface details are retrieved from the cache."
  (let ((lv-lilypond-internals--interface-cache
         (make-hash-table :test #'equal)))

    ;; First call populates the cache.
    (let ((details
           (lv-lilypond-internals-interface-details
            "stem-interface")))

      (should details)
      (should
       (gethash "stem-interface"
                lv-lilypond-internals--interface-cache))

      ;; A cached lookup must not access GNU Info.
      (cl-letf (((symbol-function 'Info-find-node)
                 (lambda (&rest _args)
                   (ert-fail
                    "Info-find-node called despite cached interface"))))

        (should
         (equal details
                (lv-lilypond-internals-interface-details
                 "stem-interface")))))))

(ert-deftest lv-lilypond-internals-test-grob-interfaces ()
  "Test discovery of interfaces supported by a grob."
  (let ((interfaces
         (lv-lilypond-internals-grob-interfaces "Stem" t)))

    (should (equal interfaces
                   '("grob-interface"
                     "item-interface"
                     "stem-interface")))))

(ert-deftest lv-lilypond-internals-test-grob-interfaces-cache ()
  "Test that grob interface lookups use cached results."
  (let ((lv-lilypond-internals--grob-interfaces-cache
         (make-hash-table :test #'equal)))

    ;; First call populates the cache.
    (let ((interfaces
           (lv-lilypond-internals-grob-interfaces "Stem")))

      (should interfaces)
      (should
       (gethash "Stem"
                lv-lilypond-internals--grob-interfaces-cache))

      ;; The second call must not parse the documentation again.
      (cl-letf (((symbol-function
                  'lv-lilypond-internals--parse-grob-interfaces)
                 (lambda (&rest _args)
                   (ert-fail
                    "Parser called despite cached interfaces"))))

        (should
         (equal interfaces
                (lv-lilypond-internals-grob-interfaces
                 "Stem")))))))

(ert-deftest lv-lilypond-internals-test-grob-interfaces-clear-cache ()
  "Test that clearing caches also clears grob interface data."
  (let ((lv-lilypond-internals--grob-interfaces-cache
         (make-hash-table :test #'equal)))

    (puthash "Stem"
             '("stem-interface")
             lv-lilypond-internals--grob-interfaces-cache)

    (should
     (= (hash-table-count
         lv-lilypond-internals--grob-interfaces-cache)
        1))

    (lv-lilypond-internals-clear-cache)

    (should
     (= (hash-table-count
         lv-lilypond-internals--grob-interfaces-cache)
        0))))

(ert-deftest lv-lilypond-internals-test-grob-subproperties ()
  "Test discovery of grob subproperties through interfaces."
  (let ((entries
         (lv-lilypond-internals-grob-subproperties
          "Stem" "details" t)))

    (should (= (length entries) 5))

    (dolist (name '("beamed-extreme-minimum-free-lengths"
                    "beamed-lengths"
                    "beamed-minimum-free-lengths"
                    "lengths"
                    "stem-shorten"))
      (should
       (cl-find-if
        (lambda (entry)
          (equal (plist-get entry :name) name))
        entries)))))

(ert-deftest lv-lilypond-internals-test-grob-subproperty-description ()
  "Test that subproperty descriptions are preserved."
  (let* ((entries
          (lv-lilypond-internals-grob-subproperties
           "Stem" "details"))
         (entry
          (cl-find-if
           (lambda (item)
             (equal (plist-get item :name)
                    "beamed-lengths"))
           entries)))

    (should entry)
    (should
     (equal
      (plist-get entry :description)
      "List of stem lengths given beam multiplicity."))))

(ert-deftest lv-lilypond-internals-test-grob-subproperties-cache ()
  "Test that grob subproperty lookups use the cache."
  (let ((lv-lilypond-internals--subproperties-cache
         (make-hash-table :test #'equal)))

    (let ((entries
           (lv-lilypond-internals-grob-subproperties
            "Stem" "details")))

      (should entries)

      (cl-letf
          (((symbol-function
             'lv-lilypond-internals-grob-interfaces)
            (lambda (&rest _args)
              (ert-fail "Grob interfaces accessed despite cache"))))

        (should
         (equal entries
                (lv-lilypond-internals-grob-subproperties
                 "Stem" "details")))))))

(ert-deftest lv-lilypond-internals-test-grob-subproperties-clear-cache ()
  "Test that clearing caches also clears subproperty data."
  (let ((lv-lilypond-internals--subproperties-cache
         (make-hash-table :test #'equal)))

    (puthash
     (cons "Stem" "details")
     '((:name "beamed-lengths"))
     lv-lilypond-internals--subproperties-cache)

    (should
     (= (hash-table-count
         lv-lilypond-internals--subproperties-cache)
        1))

    (lv-lilypond-internals-clear-cache)

    (should
     (= (hash-table-count
         lv-lilypond-internals--subproperties-cache)
        0))))


(provide 'lv-lilypond-internals-tests)

;;; lv-lilypond-internals-tests.el ends here
