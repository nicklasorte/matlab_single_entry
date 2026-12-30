function folder = part0_site_folder_rev1(rev_folder, label)
%PART0_SITE_FOLDER_REV1 A site's folder, checked before Part 0 writes or deletes in it.
%   folder = PART0_SITE_FOLDER_REV1(rev_folder, label) returns
%   <rev_folder>/<label>. The folder doesn't have to exist.
%
%   Errors: agg:Part0 when the label isn't made of letters, digits, - and _
%   (".." or a blank would name another folder), or when the folder is a
%   link: Part 0 deletes old results, and through a link it would delete
%   files outside the Rev folder, or another site's files inside it (RT-54).
%
%   Built-ins: java.nio.file.Path.toRealPath, which follows links and
%   Windows junctions. isfolder and dir don't show a link. The folder's own
%   name is compared without upper and lower case, because macOS and Windows
%   return the name on the disk, and no two sites differ by case only.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folder (1, 1) string {mustBeFolder}
    label (1, 1) string
end
if isempty(regexp(label, "^[A-Za-z0-9_\-]+$", "once"))
    error("agg:Part0", "Site label ""%s"" can't be a folder name: use letters, digits, - and _ only.", label);
end
folder = fullfile(rev_folder, label);
if isfolder(folder)
    real = @(f) java.io.File(char(f)).toPath().toRealPath(javaArray("java.nio.file.LinkOption", 0));
    at = real(folder);
    if ~at.getParent().equals(real(rev_folder)) || ~strcmpi(char(at.getFileName().toString()), label)
        error("agg:Part0", "%s is a link to another folder. Part 0 deletes old results, so it needs a real folder.", folder);
    end
end
end
