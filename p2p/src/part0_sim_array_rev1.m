function bs = part0_sim_array_rev1(app, tx, eirp)
%PART0_SIM_ARRAY_REV1 The 9-column transmitter list, built the same way for every mode.
%   bs = PART0_SIM_ARRAY_REV1(app, tx, eirp) returns sim_array_list_bs, one
%   row per transmitter:
%     1 latitude        2 longitude       3 height above ground (m)
%     4 EIRP            5 ID              6 EIRP pattern number (1)
%     7 sector azimuth  8 not used (0)    9 area code: 1 urban, 2 suburban,
%                                           3 rural
%   Part 1 reads columns 1 to 3 and 9. Part 2 reads columns 1 to 7 and
%   matches whole rows (create_on_list_bs_GPT_rev1 uses intersect by rows),
%   so every value has to be finite: NaN never equals NaN, and a row with
%   NaN can't be turned off.
%
%   Inputs
%     tx    table, one row per transmitter: latitude, longitude, height_m,
%           azimuth_deg, id, area_code. For towers it is the table from
%           read_base_stations_rev1. For handsets, azimuth_deg is 0 and
%           area_code is 1, so clutter applies
%     eirp  one EIRP for every row: dBm/MHz for towers, dBm for handsets
%
%   Errors: agg:Part0 (a missing column, a value that isn't finite, an ID
%   that repeats, an area code that isn't 1, 2, or 3, or coordinates out of
%   range).
%
%   Built-ins: unique, ismember.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    tx table
    eirp (1, 1) double {mustBeFinite}
end
need = ["latitude", "longitude", "height_m", "azimuth_deg", "id", "area_code"];
lost = setdiff(need, string(tx.Properties.VariableNames), "stable");
if ~isempty(lost)
    error("agg:Part0", "The transmitter table has no column %s.", strjoin(lost, ", "));
end
n = height(tx);
bs = [tx.latitude, tx.longitude, tx.height_m, repmat(eirp, n, 1), tx.id, ones(n, 1), tx.azimuth_deg, zeros(n, 1), tx.area_code];
bs = double(bs);
if any(~isfinite(bs), "all")
    [r, c] = find(~isfinite(bs), 1);
    error("agg:Part0", "Transmitter row %d, column %d isn't finite. Part 2 matches whole rows, so every value has to be a number.", r, c);
elseif any(abs(bs(:, 1)) > 90 | abs(bs(:, 2)) > 180)
    error("agg:Part0", "A transmitter latitude or longitude is out of range.");
elseif numel(unique(bs(:, 5))) < n
    error("agg:Part0", "A transmitter ID repeats. Part 2 needs one ID per row.");
elseif ~all(ismember(bs(:, 9), 1:3))
    error("agg:Part0", "An area code isn't 1 (urban), 2 (suburban), or 3 (rural).");
end
end
