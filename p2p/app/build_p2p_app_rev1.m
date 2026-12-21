function results = build_p2p_app_rev1(opts)
%BUILD_P2P_APP_REV1 Build the compiled 7 GHz P2P app (p2p_bugsplat_app_rev1) with MATLAB Compiler.
%   results = BUILD_P2P_APP_REV1() builds the app on this computer (build
%   on Windows for the Windows servers). It:
%     1. Sets up the pipeline's folders and libraries (setup_p2p_rev1).
%     2. Writes p2p_build_info_rev1.csv: this checkout's commit and the
%        pinned library commits, since a compiled app has no .git folder
%        (p2p_pinned_commit_rev1 reads it in the app).
%     3. Packs every pipeline folder (matlab_single_entry src, lib, data,
%        ext/matlab_itm, FDR_itu_337, p2p/src, and the pinned libraries,
%        the tiger2023 census files included), the build info, and
%        SEADLib.dll from seadlib_dll when it's there.
%     4. Builds a standalone app whose main file is
%        p2p_bugsplat_app_launch_rev1, into output_dir.
%   The app carries a fixed pipeline version: rebuild it to take new code.
%   It runs on the free MATLAB Runtime of the same release (R2025b).
%
%   Name-value options:
%     output_dir   where the app goes (default: build_app next to
%                  matlab_single_entry)
%     code_folder  passed to setup_p2p_rev1 ("" for its default)
%     seadlib_dll  SEADLib.dll to pack (default C:\USGS\SEADLib.dll; left
%                  out with a note when it isn't there)
%
%   DRAFT//PRE-DECISIONAL.

arguments
    opts.output_dir (1, 1) string = ""
    opts.code_folder (1, 1) string = ""
    opts.seadlib_dll (1, 1) string = "C:\USGS\SEADLib.dll"
end
app_folder = string(fileparts(mfilename("fullpath")));
p2p_root = fileparts(app_folder);
repo = fileparts(p2p_root);
addpath(p2p_root);
[~, folders] = setup_p2p_rev1(code_folder=opts.code_folder, add_paths=false);
folders = [string(folders(:)); fullfile(p2p_root, "src"); app_folder];
folders = unique(folders(isfolder(folders)), "stable");
addpath(folders{:});

output_dir = opts.output_dir;
if output_dir == ""
    output_dir = fullfile(fileparts(repo), "build_app");
end
if ~isfolder(output_dir)
    mkdir(output_dir);
end
stage = fullfile(tempdir, "p2p_app_build_" + string(feature("getpid")));
if ~isfolder(stage)
    mkdir(stage);
end
info_file = p2p_write_build_info_rev1(fullfile(stage, "p2p_build_info_rev1.csv"));
fprintf("Build info:\n%s\n", strjoin(readlines(info_file), newline));

extra = [folders; info_file];
if isfile(opts.seadlib_dll)
    extra(end + 1) = opts.seadlib_dll;
else
    fprintf("Note: %s isn't here, so the app is built without SEADLib.dll (matlab_itm only).\n", opts.seadlib_dll);
end
build_opts = compiler.build.StandaloneApplicationOptions(fullfile(app_folder, "p2p_bugsplat_app_launch_rev1.m"), ...
    ExecutableName="p2p_bugsplat_app_rev1", OutputDir=output_dir, AdditionalFiles=cellstr(extra), ...
    Verbose="off");
results = compiler.build.standaloneApplication(build_opts);
fprintf("Built %s\n", strjoin(string(results.Files), ", "));
end
