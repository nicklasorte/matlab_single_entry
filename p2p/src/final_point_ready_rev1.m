function ready = final_point_ready_rev1(files, digest)
%FINAL_POINT_READY_REV1 True if a receive point's final part 1 files are done for these inputs.
%   ready = FINAL_POINT_READY_REV1(files, digest) is Nick's
%   persistent_var_exist_with_corruption (matlab_single_entry), ported with
%   a bound on retries and a digest check, for the final files part 1
%   writes for one receive point (ITM_pathloss_<k>_..., ITM_prop_mode_...,
%   P2108_clutter_loss_...). It's true only if every file exists, loads,
%   and holds part1_digest equal to digest (the location's SHA-256 digest).
%     - Missing file: not ready.
%     - A file that won't load ("File might be corrupt", "Cannot read file",
%       "Unable to read", "Unexpected end-of-file") is deleted, as the
%       original does, and the point isn't ready.
%     - A file without part1_digest (rev16 or an earlier rev17) or with
%       another digest isn't ready. It isn't deleted: the next save
%       replaces it atomically.
%
%   Built-ins: isfile, load, lastwarn, delete.

arguments
    files (1, :) string
    digest (1, 1) string
end
ready = false;
for f = files
    if ~is_ready(f, digest)
        return
    end
end
ready = true;
end

function ok = is_ready(file, digest)
% True when the file loads and carries this digest
ok = false;
for attempt = 1:3
    if ~isfile(file)
        return
    end
    lastwarn("");
    try
        S = load(file, "part1_digest");
    catch err
        if ~isfile(file)
            return
        end
        if is_corrupt(err.message) || attempt == 3
            delete_quietly(file);
            return
        end
        pause(0.2)
        continue
    end
    if is_corrupt(lastwarn())
        delete_quietly(file);
        return
    end
    ok = isfield(S, "part1_digest") && string(S.part1_digest) == digest;
    return
end
end

function tf = is_corrupt(msg)
% True when a load error or warning says that the file is damaged
tf = contains(string(msg), ["corrupt" "Cannot read file" "Unable to read" "Unexpected end-of-file" ...
    "not a binary MAT-file"], IgnoreCase=true);
end

function delete_quietly(file)
% Delete the file. A failure is ignored, because another server may have done it
try
    delete(file);
catch
end
end
