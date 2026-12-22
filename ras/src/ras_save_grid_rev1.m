function ras_save_grid_rev1(file, sim_array_list_bs)
%RAS_SAVE_GRID_REV1 Replace a site's sim_array_list_bs file in one step.
%   RAS_SAVE_GRID_REV1(file, sim_array_list_bs) saves to a temporary file in
%   the same folder and moves it into place, so another server never reads
%   half a file.
%
%   Built-ins: movefile isn't atomic, so this uses Java's Files.move.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    file (1, 1) string
    sim_array_list_bs (:, :) double {mustBeNonempty}
end
temp = string(tempname(fileparts(file))) + ".mat";
save(temp, "sim_array_list_bs");
java.nio.file.Files.move(java.io.File(temp).toPath(), java.io.File(file).toPath(), ...
    [java.nio.file.StandardCopyOption.REPLACE_EXISTING, java.nio.file.StandardCopyOption.ATOMIC_MOVE]);
end
