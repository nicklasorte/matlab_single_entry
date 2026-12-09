function setup_single_entry_rev1(app)
%SETUP_SINGLE_ENTRY_REV1 Put this repository and its linked repositories on the path.
%   SETUP_SINGLE_ENTRY_REV1(app) adds, in this order (first wins):
%     src/                     new and server-safe revisions
%     lib/                     Nick's existing functions, copied unchanged (data/SOURCES.md)
%     ext/matlab_itm           ITM (git submodule)
%     ext/itu_p2108/src        P.2108 clutter (git submodule)
%     ext/FDR_itu_337/src      SM.337 FDR (git submodule)
%     data/                    .mat files the lib/ code loads
%   It does nothing in a compiled app, where the path is fixed at build time.
%
%   app: the app object, or any number to print to the command window.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app = 1 %#ok<INUSA> app keeps the shared call signature
end
if isdeployed
    return
end
repo = string(fileparts(mfilename('fullpath')));
ext = fullfile(repo, "ext");
need = [fullfile(ext, "matlab_itm", "itm_pathloss_rev1.m"), ...
        fullfile(ext, "itu_p2108", "src", "p2108_terrestrial_rev1.m"), ...
        fullfile(ext, "FDR_itu_337", "src", "fdr_sm337_vec_rev1.m")];
missing = need(~isfile(need));
if ~isempty(missing)
    error('single_entry:Submodules', ...
        'Linked repositories are missing (%s). Run: git submodule update --init', ...
        strjoin(missing, ', '));
end
folders = [fullfile(repo, "data"), fullfile(ext, "FDR_itu_337", "src"), ...
           fullfile(ext, "itu_p2108", "src"), fullfile(ext, "matlab_itm"), ...
           fullfile(repo, "lib"), fullfile(repo, "src")];
for f = folders
    if isfolder(f)
        addpath(f);   % each addpath puts f first, so src/ ends up first
    end
end
end
