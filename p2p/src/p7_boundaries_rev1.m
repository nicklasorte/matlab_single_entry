function c = p7_boundaries_rev1(c, tf_tracts)
%P7_BOUNDARIES_REV1 Add the urban area boundaries, and the tract boundaries if asked, to the census struct.
%   c = P7_BOUNDARIES_REV1(c, tf_tracts)
%   Adds, unless c has them:
%     ua_boundary     cell, one row per urban area: name, UACE, [lat lon] boundary,
%                     population, [lat lon] centroid, points of its blocks, and their people
%     tract_boundary  with tf_tracts, a cell of [lat lon] boundaries in the order of
%                     c.tracts; empty for a tract that is all water
%   Both are in census_2020_dataset, data/tiger2023, which setup_p2p_rev1 puts on the path.
%   Errors: p2p:Part7Inputs. Built-ins: which, load, mat2cell.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    c (1, 1) struct
    tf_tracts (1, 1) logical
end
if ~isfield(c, "ua_boundary")
    c.ua_boundary = load(find_file("cell_urbanarea_boundary_2020_2023.mat")).cell_ua_boundary_2020;
end
if tf_tracts && ~isfield(c, "tract_boundary")
    b = load(find_file("census_tract_boundary_2020_2023.mat"));
    if ~isequal(b.geoid, c.tracts(:, 1))
        error("p2p:Part7Inputs", "The tract boundaries and the tract array don't have the same tracts.");
    end
    v = double(b.vertices) / 1e6;                             % as tract_boundaries_rev1 in that repo, whose src isn't on the path
    v(b.vertices(:, 1) == intmax("int32"), :) = NaN;
    c.tract_boundary = mat2cell(v, diff([0; b.last]), 2);
end
end

function f = find_file(name)
f = string(which(name));
if f == ""
    error("p2p:Part7Inputs", "Can't find %s. Pin a census_2020_dataset commit that has it, and run setup_p2p_rev1.", name);
end
end
