function r = compile_7ghz_p2p_app_rev1(opts)
%COMPILE_7GHZ_P2P_APP_REV1 Download everything the 7 GHz P2P app needs, then compile it. One file, no other setup.
%   Download this one file, open it in MATLAB R2025b on Windows, and press
%   Run, or type:
%     r = compile_7ghz_p2p_app_rev1();
%   Settings are name-value arguments, for example:
%     r = compile_7ghz_p2p_app_rev1(code_folder="C:\p2p_app", tf_build=false);
%
%   It:
%     1. Checks MATLAB R2025b, MATLAB Compiler, and the toolboxes.
%     2. Downloads matlab_single_entry with matlab_itm, itu_p2108, and
%        FDR_itu_337 into code_folder, or updates a copy that's already
%        there, and then the other repos at their pinned commits
%        (p2p/config/dependencies_p2p_rev1.csv).
%     3. Prints where the app's files are.
%     4. Compiles the app (p2p/app/build_p2p_app_rev1.m) and prints where
%        the finished app is.
%
%   To compile it yourself instead, use tf_build = false. It then stops
%   after step 3; run build_p2p_app_rev1 in the folder it prints. The app is
%   p2p_bugsplat_app_rev1.m, and its main file for MATLAB Compiler is
%   p2p_bugsplat_app_launch_rev1.m.
%
%   Name-value options:
%     code_folder   where the repos go (default: p2p_app_code next to this
%                   file). Keep the path short on Windows
%     output_dir    where the compiled app goes (default: <code_folder>/build_app)
%     pipeline_ref  "main" (default, the newest code) or a commit
%     seadlib_dll   packed into the app when it's there (default
%                   C:\USGS\SEADLib.dll)
%     tf_build      true (default) compiles; false only downloads
%
%   Output: r, a struct with code_folder, app_folder, commit, app_file, and
%   build_files (empty when tf_build is false).
%
%   The compiled app runs on computers with the free MATLAB Runtime R2025b.
%   It opens a Rev folder that's already built (run_7ghz_p2p_rev1.m with
%   stop_after = "rev_folder" builds one). It keeps the code it was compiled
%   with: run this again to compile newer code.
%
%   Errors: p2pApp:Matlab, p2pApp:Toolbox, p2pApp:Download, p2pApp:Changed,
%   and those of build_p2p_app_rev1.
%
%   Built-ins: gitclone, gitrepo, fetch, merge, createBranch, switchBranch,
%   compiler.build.standaloneApplication (no git program needed).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    opts.code_folder (1, 1) string = ""
    opts.output_dir (1, 1) string = ""
    opts.pipeline_ref (1, 1) string = "main"
    opts.seadlib_dll (1, 1) string = "C:\USGS\SEADLib.dll"
    opts.tf_build (1, 1) logical = true
    opts.pipeline_url (1, 1) string = "https://github.com/nicklasorte/matlab_single_entry.git"   % tests
end

% 1. This computer
if string(version("-release")) ~= "2025b"
    error("p2pApp:Matlab", "Use MATLAB R2025b (this is R%s). The servers' MATLAB Runtime must be the same release.", version("-release"));
end
need = ["Mapping Toolbox", "Statistics and Machine Learning Toolbox", "Parallel Computing Toolbox"];
if opts.tf_build
    need(end + 1) = "MATLAB Compiler";
end
v = ver;
missing = setdiff(need, string({v.Name}));
if ~isempty(missing)
    error("p2pApp:Toolbox", "Install these first (Home > Add-Ons): %s.", strjoin(missing, ", "));
end
if ~ispc
    fprintf("Note: an app compiled here runs only on this kind of computer. Compile on Windows for the Windows servers.\n");
end

% 2. The code
code_folder = opts.code_folder;
if code_folder == ""
    code_folder = fullfile(fileparts(mfilename("fullpath")), "p2p_app_code");
end
if ~isfolder(code_folder)
    mkdir(code_folder);
end
code_folder = string(what(code_folder).path);        % full path
repo = fullfile(code_folder, "matlab_single_entry");
commit = get_code(opts.pipeline_url, repo, opts.pipeline_ref);
rehash
clear functions %#ok<CLFUNC> a rerun in the same session must use the code it just downloaded

% The other repos, at their pinned commits (needed before anyone compiles)
old_path = path;
restore_path = onCleanup(@() path(old_path));
addpath(fullfile(repo, "p2p"));
info = setup_p2p_rev1(code_folder=code_folder, add_paths=false);

% 3. Where things are
app_folder = fullfile(repo, "p2p", "app");
app_file = fullfile(app_folder, "p2p_bugsplat_app_rev1.m");
fprintf("\nDownloaded into %s\n", code_folder);
fprintf("  %-26s %s\n", "matlab_single_entry", extractBefore(commit, 8));
fprintf("  %-26s %s\n", [info.name, info.commit].');
fprintf("\nThe app:            %s\nMain file to compile: %s\nBuild script:       %s\n\n", app_file, ...
    fullfile(app_folder, "p2p_bugsplat_app_launch_rev1.m"), fullfile(app_folder, "build_p2p_app_rev1.m"));
r = struct(code_folder=code_folder, app_folder=app_folder, commit=commit, app_file=app_file, build_files=strings(0, 1));
if ~opts.tf_build
    return
end

% 4. Compile
output_dir = opts.output_dir;
if output_dir == ""
    output_dir = fullfile(code_folder, "build_app");
end
fprintf("Compiling. This takes several minutes.\n");
t0 = tic;
addpath(app_folder);
b = build_p2p_app_rev1(output_dir=output_dir, code_folder=code_folder, seadlib_dll=opts.seadlib_dll);
r.build_files = string(b.Files(:));
fprintf("\nDone in %.0f min. Copy these to each server, which needs MATLAB Runtime R2025b:\n%s\n", ...
    toc(t0)/60, strjoin("  " + r.build_files, newline));
end

% ------------------------------------------------------------------------
function commit = get_code(url, repo, ref)
% matlab_single_entry with its submodules, at ref; a folder with changes of
% its own is never touched
if ~isfolder(fullfile(repo, ".git"))
    fprintf("Downloading matlab_single_entry into %s\n", repo);
    try
        gitclone(url, repo, RecurseSubmodules=true);
    catch err
        error("p2pApp:Download", "Couldn't download %s: %s", url, err.message);
    end
    g = gitrepo(repo);
else
    fprintf("Updating %s\n", repo);
    g = gitrepo(repo);
    if ~isempty(g.ModifiedFiles)
        error("p2pApp:Changed", "%s has changes of its own. Move that folder, or use another code_folder.", repo);
    end
    try
        fetch(g);
    catch err
        error("p2pApp:Download", "Couldn't update %s (%s). Delete it, or use another code_folder.", repo, err.message);
    end
end
if ref == "main"
    if string(g.CurrentBranch.Name) ~= "main"
        switchBranch(g, "main");
    end
    merge(g, "origin/main");
elseif ~startsWith(g.LastCommit.ID, ref)
    pin = "pin_" + ref;
    try
        switchBranch(g, pin);
    catch
        try
            createBranch(g, pin, StartPoint=ref);
        catch err
            error("p2pApp:Download", "Commit %s isn't in %s: %s", ref, url, err.message);
        end
        switchBranch(g, pin);
    end
end
g = gitrepo(repo);
% MATLAB has no submodule update (R2025b), so a move to a commit with other
% submodule commits shows up as a changed file here
need = [fullfile(repo, "ext", "matlab_itm", "itm_pathloss_rev1.m"), fullfile(repo, "ext", "FDR_itu_337", "src", "fdr_sm337_vec_rev1.m")];
if ~all(isfile(need)) || ~isempty(g.ModifiedFiles)
    error("p2pApp:Download", "The linked code in %s (ext) doesn't match commit %s. Delete that folder and run this again.", ...
        repo, extractBefore(string(g.LastCommit.ID), 8));
end
commit = string(g.LastCommit.ID);
end
