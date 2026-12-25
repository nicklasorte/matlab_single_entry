function [tracts, people] = p4_members_in_zone_rev1(cells, geo, pop, tz)
%P4_MEMBERS_IN_ZONE_REV1 Member tracts of each area whose centroid is in each zone, and their people.
%   [tracts, people] = P4_MEMBERS_IN_ZONE_REV1(cells, geo, pop, tz)
%     cells     census_2020_dataset urban area or PEA cell (column 6: member tracts)
%     geo, pop  geo ID and population of each tract
%     tz        tracts by zones, logical (s5_tract_zone_rev1)
%   Both outputs are sparse, areas by zones.
%   Errors: p2p:Part4Inputs. Built-ins: ismember, sparse.
%
%   DRAFT//PRE-DECISIONAL.

m = size(cells, 1);
own = repelem((1:m).', cellfun(@numel, cells(:, 6)));
ids = cellfun(@(v) v(:), cells(:, 6), UniformOutput=false);
[found, at] = ismember(vertcat(ids{:}), geo);
if ~all(found)
    error("p2p:Part4Inputs", "%d member tract(s) aren't in the tract array.", nnz(~found));
end
M = sparse(own, at, 1, m, numel(geo));
tracts = M * double(tz);
people = (M .* pop.') * double(tz);
end
