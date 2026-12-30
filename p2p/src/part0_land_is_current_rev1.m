function tf = part0_land_is_current_rev1(app, rev_folder, label, header, row, elevation_fn)
%PART0_LAND_IS_CURRENT_REV1 True when a finished site's land rule would keep the same points now.
%   tf = PART0_LAND_IS_CURRENT_REV1(app, rev_folder, label, header, row,
%       elevation_fn) is true at once for a row with a blank land_rule.
%   Otherwise it applies part0_land_filter_rev1 again to the whole grid that
%   Part 0 saved in <label>_land_filter.mat, and compares. So new terrain tiles
%   or another US boundary file make Part 0 compute the site again exactly when
%   they change which points stay. part0_is_current_rev1 checks everything else.
%
%   A file that is missing or won't load counts as not current.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app
    rev_folder (1, 1) string
    label (1, 1) string
    header (1, :) string
    row (1, :) cell
    elevation_fn function_handle {mustBeScalarOrEmpty} = function_handle.empty
end
tf = isempty(cell_option_rev1(app, header, row, "land_rule"));
if tf
    return
end
try
    old = load(fullfile(rev_folder, label, label + "_land_filter.mat"), "land_filter").land_filter;
    lat = old.lat;
    lon = old.lon;
    was = old.keep;
catch
    return
end
tf = isequal(part0_land_filter_rev1(app, header, row, label, lat, lon, elevation_fn=elevation_fn), was);
end
