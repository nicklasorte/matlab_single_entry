function c = p7_boundaries_rev1(c, tf_tracts)
%P7_BOUNDARIES_REV1 Add the urban area boundaries, and the tract boundaries if asked, to the census struct.
%   c = P7_BOUNDARIES_REV1(c, tf_tracts)
%   Adds, unless c has them:
%     ua_boundary     cell, one row per urban area: name, UACE, [lat lon] boundary,
%                     population, [lat lon] centroid, points of its blocks, and their people.
%                     The boundary is the Census Bureau's full detail, because it says not to
%                     calculate areas from its simplified one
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
    f = load(find_file("urbanarea_boundary_full_2020_2023.mat"));
    if ~isequal(f.uace, cell2mat(c.ua_boundary(:, 2)))
        error("p2p:Part7Inputs", "The two urban area boundary files don't have the same urban areas.");
    end
    c.ua_boundary(:, 3) = unpacked(f);
end
if tf_tracts && ~isfield(c, "tract_boundary")
    b = load(find_file("census_tract_boundary_2020_2023.mat"));
    if ~isequal(b.geoid, c.tracts(:, 1))
        error("p2p:Part7Inputs", "The tract boundaries and the tract array don't have the same tracts.");
    end
    c.tract_boundary = unpacked(b);
end
end

function c = unpacked(b)
% As unpack_boundaries_rev1 in that repo, whose src isn't on the path
% SOURCE: census_2020_dataset stores vertices as whole millionths of a degree. The lowest int32
% marks a break between rings
v = double(b.vertices) / 1e6;
v(b.vertices(:, 1) == intmax("int32"), :) = NaN;
c = mat2cell(v, diff([0; b.last]), 2);
end

function f = find_file(name)
% Path of a census file, or stop when it is not on the path
f = string(which(name));
if f == ""
    error("p2p:Part7Inputs", "Can't find %s. Pin a census_2020_dataset commit that has it, and run setup_p2p_rev1.", name);
end
end
