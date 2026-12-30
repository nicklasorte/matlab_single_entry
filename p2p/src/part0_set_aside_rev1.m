function [moved, old] = part0_set_aside_rev1(app, rev_folder, labels, opts)
%PART0_SET_ASIDE_REV1 Move the folders of sites that aren't in the run out of the way.
%   moved = PART0_SET_ASIDE_REV1(app, rev_folder, labels) moves each folder
%   in rev_folder that belongs to a site not on labels to
%     <rev_folder>/set aside/<old label> <date and time>
%   and returns the new paths (string column, empty when nothing moved).
%   Nothing is deleted: the old site's path loss and results stay in there.
%   check_rev_folder_ready_rev1 and Parts 0 to 2 ignore "set aside". No site
%   can have that name, because a label can't hold a blank.
%
%   A folder belongs to a site when a file in it starts with the folder's name
%   and an underscore, as Part 0's files do. An empty folder counts too: Part 0
%   makes the folder first. Any other folder stays where it is, and the ready
%   check names it.
%   Labels are compared with upper and lower case: when K1 becomes k1, the
%   files inside still say K1, so the folder moves and k1 starts new.
%
%   [moved, old] = PART0_SET_ASIDE_REV1(..., tf_move=false) moves nothing, and
%   old holds the labels that it would move.
%
%   init_aggregate_rev_folder_rev1 calls it while it holds the build claim,
%   so one server at a time moves folders. It stops before it moves anything
%   when Part 0 on another server holds a claim on one of the sites. A claim
%   from a stopped run doesn't count: the server isn't running, or the claim
%   is older than Part 0's own limit of 900 s.
%
%   Errors: agg:SetAside.
%
%   Library: claim_is_dead_rev1. Built-ins: dir, java.nio.file.Files.move
%   with ATOMIC_MOVE. movefile considered; it copies and deletes, so a
%   killed run could leave half a folder in each place.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    rev_folder (1, 1) string {mustBeFolder}
    labels (:, 1) string
    opts.tf_move (1, 1) logical = true
end
moved = strings(0, 1);
d = dir(rev_folder);
old = string({d([d.isdir]).name}).';
old = setdiff(old(~startsWith(old, ".") & old ~= "set aside"), labels);
old = old(arrayfun(@(x) is_site(fullfile(rev_folder, x), x), old));
if isempty(old) || ~opts.tf_move
    return
end
for label = old.'
    claim = fullfile(rev_folder, label, label + "_part0_claim.txt");
    c = dir(claim);
    if ~isempty(c) && ~claim_is_dead_rev1(claim) && seconds(datetime("now") - datetime(c(1).datenum, ConvertFrom="datenum")) < 900
        error("agg:SetAside", "%s isn't in the run any more, but another server is working on it. Wait for that server, or, if it was stopped, delete %s. Then run again.", label, claim);
    end
end
aside = fullfile(rev_folder, "set aside");
[~, ~] = mkdir(aside);
stamp = " " + string(datetime("now", Format="yyyy-MM-dd HHmmss"));
for label = old.'
    to = fullfile(aside, label + stamp);
    k = 1;
    while isfolder(to)                             % moved twice within a second
        k = k + 1;
        to = fullfile(aside, label + stamp + " " + k);
    end
    from = fullfile(rev_folder, label);
    try
        opt = javaArray("java.nio.file.CopyOption", 1);
        opt(1) = java.nio.file.StandardCopyOption.ATOMIC_MOVE;
        java.nio.file.Files.move(java.io.File(char(from)).toPath(), java.io.File(char(to)).toPath(), opt);
    catch e
        error("agg:SetAside", "%s isn't in the run any more, and its folder can't be moved. Close any file that is open in it, or move %s out of the Rev folder yourself. Then run again. (%s)", label, from, e.message);
    end
    moved(end + 1, 1) = to; %#ok<AGROW> a few sites
end
end

function tf = is_site(folder, label)
% True for a folder that Part 0 made
d = dir(folder);
name = string({d(~[d.isdir]).name});
name = name(~startsWith(name, "."));               % .DS_Store
tf = any(startsWith(name, label + "_")) || (isempty(name) && all(ismember({d([d.isdir]).name}, {'.', '..'})));
end
