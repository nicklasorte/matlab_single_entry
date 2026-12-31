function K = p4_link_table_rev1(links, band)
%P4_LINK_TABLE_REV1 One row per workbook link: GMF numbers, frequencies, and shared-number groups.
%   K = P4_LINK_TABLE_REV1(links, band)
%     links  the links table (read_p2p_links_rev1); band [low high] MHz
%   Columns: study_link_id, gmf_a, gmf_b (runs of spaces collapsed), group (links
%   that share a GMF number), a_mhz, a_in_band, b_mhz, b_in_band (each end's
%   transmit frequencies), other_path (its group joins different paths),
%   shares_with, usable (both GMF numbers have a digit).
%   Errors: p2p:Part4Inputs. Shared by parts 4 and 6.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    links table
    band (1, 2) double {mustBeFinite, mustRise(band)}      % MHz: low, high
end
cols = ["Study LINK ID", "A_SITE_Serial Number", "B_SITE_Serial Number", "A_LAT_WGS84", "A_LON_WGS84", "B_LAT_WGS84", "B_LON_WGS84"];
have = string(links.Properties.VariableNames);
if ~all(ismember(cols, have))
    error("p2p:Part4Inputs", "The links table needs %s.", strjoin("""" + cols(~ismember(cols, have)) + """", ", "));
end
tidy = @(s) regexprep(strip(string(s)), "\s+", " ");          % as in the KML files
K = table(strip(string(links.("Study LINK ID"))), tidy(links.("A_SITE_Serial Number")), tidy(links.("B_SITE_Serial Number")), ...
    VariableNames=["study_link_id", "gmf_a", "gmf_b"]);
K{:, 2:3} = fillmissing(K{:, 2:3}, "constant", "");
K.group = p4_shared_links_rev1([K.gmf_a, K.gmf_b]);
for s = ["A", "B"]
    f = links{:, have(startsWith(have, s + "_Original Freq"))};
    f(f == 0) = NaN;
    txt = compose("%g", f);
    txt(isnan(f)) = "";
    K.(lower(s) + "_mhz") = strip(regexprep(join(txt, " ", 2), " +", " "));
    % A frequency on either band edge counts as in the band
    K.(lower(s) + "_in_band") = any(f >= band(1) & f <= band(2), 2);
end
% A link whose ends (either way round) differ from another in its group
xy = links{:, cols(4:7)};
swap = xy(:, 1) > xy(:, 3) | (xy(:, 1) == xy(:, 3) & xy(:, 2) > xy(:, 4));
xy(swap, :) = xy(swap, [3 4 1 2]);
spread = zeros(height(K), 4);
for j = 1:4
    lo = accumarray(K.group, xy(:, j), [], @min);
    hi = accumarray(K.group, xy(:, j), [], @max);
    spread(:, j) = hi(K.group) - lo(K.group);
end
K.other_path = any(spread > 1e-6, 2);
G = sparse(1:height(K), K.group, 1);
[mate, link] = find(tril(G*G.', -1) + triu(G*G.', 1));        % the other links in each link's group
K.usable = has_number(K.gmf_a) & has_number(K.gmf_b);
K.shares_with = p4_join_by_rev1(K.study_link_id(mate), link, height(K));
end

function tf = has_number(s)
% A GMF serial has a digit; "", "N/A", and the like don't
tf = ~cellfun(@isempty, regexp(cellstr(s), "\d", "once"));
end

function mustRise(band)
if band(1) > band(2)
    error("p2p:Part4Inputs", "The band has to be [low high] MHz. Got [%g %g].", band(1), band(2));
end
end
