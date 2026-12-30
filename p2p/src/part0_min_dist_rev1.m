function km = part0_min_dist_rev1(header, row)
%PART0_MIN_DIST_REV1 A site's closest grid distance: the row's min_dist_km, or 1 km.
%   km = PART0_MIN_DIST_REV1(header, row) reads the optional cell_sim_data
%   column min_dist_km (km, more than 0 and 1 at most). Without the column, or
%   with a blank cell, it is 1 km, ITM's lower limit, as in every run before it.
%
%   A smaller value is for transmitters that matter only close in, such as one
%   handset. Part 0 then lays grid points from that distance on. Part 1 gives a
%   path under 1 km free-space loss, and no clutter under 0.25 km. Part 2 rounds
%   the zone's distances up to a multiple of it, in place of a whole km.
%
%   Error: p2p:SimInputs. Built-ins: matches.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    header (1, :) string
    row (1, :) cell
end
km = 1;
k = find(matches(header, "min_dist_km"));
if isempty(k)
    return
elseif ~isscalar(k)
    error("p2p:SimInputs", "cell_sim_data has %d min_dist_km columns.", numel(k));
end
v = row{k};
if isempty(v) || (isnumeric(v) && isscalar(v) && isnan(v))
    return
end
if ~(isnumeric(v) && isscalar(v) && v > 0 && v <= 1)
    error("p2p:SimInputs", "min_dist_km must be one number above 0 and at most 1.");
end
km = double(v);
end
