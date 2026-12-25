{ ... }: {
  perSystem = { pkgs, lib, system, ... }:
    let ai = import ../packages/ai { p = pkgs; };
    in lib.optionalAttrs (system == "aarch64-darwin") {
      packages = ai;
      devShells.ai = pkgs.mkShellNoCC {
        packages = [ ai.core ai.opencode ai.ask ai.benchmark ];
      };
      checks.ai-imports = pkgs.runCommand "ai-imports" {} ''
        export LITELLM_LOCAL_MODEL_COST_MAP=True HOME=$TMPDIR
        ${ai.core}/bin/python -c 'import pydantic_ai, pydantic_graph, mcp, temporalio, langfuse, litellm'
        touch $out
      '';
    };
}
