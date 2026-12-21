{ pkgs, ... }:
{
  config.plugins.lsp = {
    enable = true;
    keymaps = {
      diagnostic = {
        "]d" = "goto_next";
        "[d" = "goto_prev";
      };
      lspBuf = {
        "<Leader>rn" = "rename";
        "<Leader>ca" = "code_action";
        "<C-k>" = "signature_help";
        g0 = "document_symbol";
        gW = "workspace_symbol";
        gd = "definition";
        gD = "declaration";
        gi = "implementation";
        gr = "references";
        gt = "type_definition";
      };
    };
    onAttach = # lua
      ''
        vim.api.nvim_command("augroup LSP")
        vim.api.nvim_command("autocmd!")
        if client.server_capabilities.documentHighlightProvider then
          vim.api.nvim_command("autocmd CursorHold <buffer> lua vim.lsp.buf.document_highlight()")
          vim.api.nvim_command("autocmd CursorHoldI <buffer> lua vim.lsp.buf.document_highlight()")
          vim.api.nvim_command("autocmd CursorMoved <buffer> lua vim.lsp.util.buf_clear_references()")
        end
        vim.api.nvim_command("augroup END")

        require("completion").on_attach(client, bufnr)
      '';
    servers = {
      arduino_language_server.enable = true;
      bashls.enable = true;
      jsonls.enable = true;
      just = {
        enable = true;
        # `mod::recipe` dependencies aren't resolved into the submodule's
        # namespace (https://github.com/terror/just-lsp/issues/496), so the
        # unresolved-dependency rule flags every cross-module dependency as
        # missing (still true as of 0.11.2). Skip module-qualified names
        # (containing "::") rather than disabling the rule outright, so a
        # genuinely missing bare recipe still errors. --replace-fail makes a
        # future upstream fix (or a moved line) break the build loudly.
        package = pkgs.just-lsp.overrideAttrs (old: {
          postPatch = (old.postPatch or "") + ''
            substituteInPlace src/rule/unresolved_dependency.rs \
              --replace-fail \
                "if !recipe_names.contains(&dependency.name.value) {" \
                "if !dependency.name.value.contains(\"::\") && !recipe_names.contains(&dependency.name.value) {"
          '';
        });
      };
      pyrefly.enable = true;
      nil_ls = {
        enable = true;
        settings.diagnostics.ignored = [ "unused_binding" ]; # handled by deadnix
      };
      lua_ls = {
        enable = true;
        settings = {
          diagnostics.globals = [ "vim" ];
          runtime.version = "Lua 5.1";
        };
      };
    };
  };
}
