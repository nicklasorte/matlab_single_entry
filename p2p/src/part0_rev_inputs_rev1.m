function rev_inputs = part0_rev_inputs_rev1(app, rev_folder, rev_inputs)
%PART0_REV_INPUTS_REV1 Add the Rev folder's run inputs, Part 0's fallback for a blank cell.
%   rev_inputs = PART0_REV_INPUTS_REV1(app, rev_folder, rev_inputs) adds
%   reliability, confidence, Tpol, mitigation_dB, and max_itm_dist_km from
%   <rev_folder>/<name>.mat to the struct. A missing file adds nothing: then
%   the site's row needs the value (location_sim_inputs_rev2).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    rev_folder (1, 1) string {mustBeFolder}
    rev_inputs (1, 1) struct = struct()
end
for name = ["reliability", "confidence", "Tpol", "mitigation_dB", "max_itm_dist_km"]
    file = fullfile(rev_folder, name + ".mat");
    if isfile(file)
        rev_inputs.(name) = load(file, name).(name);
    end
end
end
