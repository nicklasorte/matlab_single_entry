function wrote = save_chunk_once_rev1(file, S, use_link)
%SAVE_CHUNK_ONCE_REV1 Save a struct to a file that's never replaced once it exists.
%   wrote = SAVE_CHUNK_ONCE_REV1(file, S, use_link) saves the fields of S
%   to file only if file doesn't exist, and returns true if this call
%   wrote it. If another process saved file first, its file is kept and
%   wrote is false. A reader never sees a half-written file.
%
%   The fields go to a temporary file in the same folder, named
%   .tmp_<uuid>_<name>.tmp so that no chunk_*.mat pattern matches it
%   (red team RT-01), then into place without replacing:
%     use_link true   java.nio.file.Files.createLink, which fails if file
%                     exists; if hard links aren't supported, the copy below
%     use_link false  java.nio.file.Files.copy with no REPLACE_EXISTING,
%                     which also fails if file exists (RT-04). A rename
%                     with ATOMIC_MOVE would replace an existing file on
%                     macOS and Linux (checked on the Mac, R2025b), so it
%                     isn't used.
%   The copy writes file in place, so a reader could see it before the
%   copy ends; the link doesn't have that gap. The temporary file is
%   always removed.
%
%   Built-ins: save (-mat), java.util.UUID, java.nio.file.Files.createLink
%   and Files.copy.

arguments
    file (1, 1) string
    S (1, 1) struct
    use_link (1, 1) logical = true
end
[folder, name, ext] = fileparts(file);
tmp = fullfile(folder, ".tmp_" + string(java.util.UUID.randomUUID()) + "_" + name + ext + ".tmp");
dst = java.io.File(char(file)).toPath();
cleanup = onCleanup(@() remove_if(tmp));
for attempt = 1:10
    if isfile(file)
        wrote = false;
        return
    end
    try
        save(tmp, "-struct", "S", "-v7", "-mat");
        src = java.io.File(char(tmp)).toPath();
        placed = false;
        if use_link
            try
                java.nio.file.Files.createLink(dst, src);
                placed = true;
            catch
                if isfile(file)
                    wrote = false;      % another process got there first
                    return
                end
            end
        end
        if ~placed
            java.nio.file.Files.copy(src, dst, javaArray("java.nio.file.CopyOption", 0));
        end
        wrote = true;
        return
    catch err
        if isfile(file)
            wrote = false;              % lost the race on the copy: keep the first file
            return
        end
        if attempt == 10
            error("p2p:ChunkCache", "Can't save %s: %s", file, err.message);
        end
        pause(0.5)
    end
end
end

function remove_if(f)
% Delete the file when it exists
if isfile(f)
    delete(f);
end
end
