;;; lv-lilypond-preview-tests.el --- Tests for LilyPond preview -*- lexical-binding: t; -*-

;;; Commentary:
;; ERT tests for LilyPond PDF preview functionality.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'lv-lilypond-preview)

(ert-deftest lv-lilypond-preview-test-no-file ()
  "Signal a user error when the buffer has no associated file."
  (with-temp-buffer
    (should-error
     (lv-lilypond-preview)
     :type 'user-error)))

(ert-deftest lv-lilypond-preview-test-missing-pdf ()
  "Signal a user error when the generated PDF does not exist."
  (with-temp-buffer
    (setq buffer-file-name "/tmp/score.ly")

    (cl-letf (((symbol-function 'file-exists-p)
               (lambda (_file) nil)))
      (should-error
       (lv-lilypond-preview)
       :type 'user-error))))

(ert-deftest lv-lilypond-preview-test-open ()
  "Test opening a generated PDF in DocView."
  (let ((expected-pdf "/tmp/score.pdf")
        (opened-file nil)
        (displayed-buffer nil)
        (docview-activated nil))

    (with-temp-buffer
      (setq buffer-file-name "/tmp/score.ly")

      (let ((pdf-buffer (generate-new-buffer " *lilypond-test-pdf*")))
        (unwind-protect
            (cl-letf (((symbol-function 'file-exists-p)
                       (lambda (file)
                         (equal file expected-pdf)))

                      ((symbol-function 'find-file-noselect)
                       (lambda (file &rest _)
                         (setq opened-file file)
                         pdf-buffer))

                      ((symbol-function 'doc-view-mode)
                       (lambda (&rest _)
                         (setq docview-activated t)))

                      ((symbol-function 'pop-to-buffer)
                       (lambda (buffer &rest _)
                         (setq displayed-buffer buffer))))

              (lv-lilypond-preview)

              (should (equal opened-file expected-pdf))
              (should docview-activated)
              (should (eq displayed-buffer pdf-buffer)))

          (kill-buffer pdf-buffer))))))

(ert-deftest lv-lilypond-preview-test-already-docview ()
  "Do not reactivate DocView when it is already active."
  (with-temp-buffer
    (setq buffer-file-name "/tmp/score.ly")

    (let ((pdf-buffer (generate-new-buffer " *lilypond-test-pdf*"))
          (docview-activated nil))

      (unwind-protect
          (cl-letf (((symbol-function 'file-exists-p)
                     (lambda (_file) t))

                    ((symbol-function 'find-file-noselect)
                     (lambda (&rest _) pdf-buffer))

                    ((symbol-function 'derived-mode-p)
                     (lambda (&rest modes)
                       (memq 'doc-view-mode modes)))

                    ((symbol-function 'doc-view-mode)
                     (lambda (&rest _)
                       (setq docview-activated t)))

                    ((symbol-function 'pop-to-buffer)
                     (lambda (&rest _) nil)))

            (lv-lilypond-preview)

            (should-not docview-activated))

        (kill-buffer pdf-buffer)))))

(provide 'lv-lilypond-preview-tests)

;;; lv-lilypond-preview-tests.el ends here
