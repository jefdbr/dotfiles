;; -*- lexical-binding: t; -*-

(setq doom-theme 'doom-one)

(setq doom-font      (font-spec :family "JetBrainsMono Nerd Font" :size 15)
      doom-big-font  (font-spec :family "JetBrainsMono Nerd Font" :size 25))

(after! doom-themes
  (setq doom-themes-enable-bold   t
        doom-themes-enable-italic t))

(setq display-line-numbers-type 'relative)

(map! :g "M-H" #'centaur-tabs-backward
      :g "M-L" #'centaur-tabs-forward)

(map! :leader
      :prefix "TAB"
      :desc "Previous workspace" "h" #'+workspace/switch-left
      :desc "Next workspace"     "l" #'+workspace/switch-right)

(map! :leader
      "SPC" #'find-file)

(after! dirvish
  (setq dirvish-header-line-format
        '(:left (path free-space))))

(defun doom/window-resize-map ()
  (interactive)
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd "h") (lambda () (interactive) (evil-window-decrease-width 2)))
    (define-key map (kbd "l") (lambda () (interactive) (evil-window-increase-width 2)))
    (define-key map (kbd "j") (lambda () (interactive) (evil-window-decrease-height 2)))
    (define-key map (kbd "k") (lambda () (interactive) (evil-window-increase-height 2)))
    (set-transient-map map t)))

(map! :leader
      :prefix "w"
      "r" nil
      :desc "Resize window" "r" #'doom/window-resize-map)

(setq evil-ex-visual-char-range nil
      evil-vsplit-window-right t
      evil-split-window-below t
      )

(after! indent-bars
  (setq indent-bars-prefer-character t))


(after! projectile
  (setq projectile-switch-project-action #'projectile-dired))

(after! apheleia
  (setq apheleia-remote-algorithm 'local))


(after! treesit
  (add-to-list 'treesit-language-source-alist
               '(kdl "https://github.com/tree-sitter-grammars/tree-sitter-kdl" "v1.1.0" "src")))

(setq proof-three-window-mode-policy 'hybrid)
(add-hook 'proof-activate-scripting-hook #'proof-layout-windows)

(use-package! msgpack)
(use-package! tramp-rpc)
(setq tramp-rpc-deploy-git-build-policy 'release)
(setq tramp-remote-path '(tramp-own-remote-path))

(use-package! caddyfile-mode
  :mode ("Caddyfile\\(?:\\..*\\)?\\'" . caddyfile-mode))

(use-package! prisma-ts-mode
  :mode "\\.prisma\\'")
;; formatter
(after! apheleia
  (setf (alist-get 'prisma-mode apheleia-mode-alist) 'prettier)
  (setf (alist-get 'prisma-ts-mode apheleia-mode-alist) 'prettier))
;; syntax highlighter
(after! treesit
  (add-to-list 'treesit-language-source-alist
               '(prisma "https://github.com/victorhqc/tree-sitter-prisma"))
  (unless (treesit-language-available-p 'prisma)
    (treesit-install-language-grammar 'prisma)))
;; lsp (eglot)
(after! eglot
  ;; Prisma: eglot derives the language id "prisma" from `prisma-ts-mode' automatically
  (add-to-list 'eglot-server-programs
               '(prisma-ts-mode "prisma-language-server" "--stdio"))
  ;; Python: force basedpyright instead of whichever server eglot finds first
  (add-to-list 'eglot-server-programs
               '((python-mode python-ts-mode) "basedpyright-langserver" "--stdio")))

;; `lsp!' is Doom's wrapper: it starts eglot when +eglot is on, lsp-mode otherwise
(add-hook 'prisma-ts-mode-hook #'lsp!)

;; debugging: dap-mode only works with lsp-mode, so use dape instead
(after! dape
  (let ((cfg (copy-tree (alist-get 'gdb dape-configs))))
    (setq cfg (plist-put cfg 'command "rust-gdb"))
    (add-to-list 'dape-configs (cons 'rust-gdb cfg))))

(after! dired
  (defun taildrop--get-devices ()
    (split-string
     (shell-command-to-string
      "tailscale status --json | jq -r '.Peer[] | select(.Online == true and .TaildropTarget == 1) | .HostName'")
     "\n" t))

  (defun taildrop-send-file (device)
    (interactive (list (completing-read "Device: " (taildrop--get-devices))))
    (let* ((files      (dired-get-marked-files))
           (total      (length (seq-filter #'file-regular-p files)))
           (count-cell (list 0))
           (dired-buf  (current-buffer)))

      (pop-to-buffer (get-buffer-create "*taildrop*")
                     '(display-buffer-at-bottom (window-height . 0.2)))

      (with-current-buffer dired-buf
        (dired-unmark-all-marks))

      (dolist (file files)
        (if (file-directory-p file)

            (with-current-buffer (get-buffer-create "*taildrop*")
              (insert (format "skipped directory: %s\n"
                              (file-name-nondirectory
                               (directory-file-name file)))))

          (make-process
           :name    "taildrop"
           :command (list "tailscale" "file" "cp" file (format "%s:" device))
           :sentinel
           (lambda (proc event)
             (when (string-match-p "finished" event)
               (cl-incf (car count-cell))
               (with-current-buffer (get-buffer-create "*taildrop*")
                 (insert (format "[%d/%d] sent %s to %s\n"
                                 (car count-cell) total
                                 (file-name-nondirectory file)
                                 device)))
               (when (= (car count-cell) total)
                 (run-at-time 2 nil
                              (lambda ()
                                (when-let (win (get-buffer-window "*taildrop*"))
                                  (delete-window win))
                                (kill-buffer "*taildrop*")))))))))))

  (map! :map dired-mode-map
        :n "C-c t" #'taildrop-send-file))
