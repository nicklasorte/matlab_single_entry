function [channel_id, channel_match] = p2p_channel_match_rev1(freq_mhz, bw_mhz, channel_table_file)
%P2P_CHANNEL_MATCH_REV1 Match assigned frequencies to the channels in a table.
%   [channel_id, channel_match] = P2P_CHANNEL_MATCH_REV1(freq_mhz, bw_mhz,
%   channel_table_file) compares each frequency and bandwidth with a channel
%   table. It only labels them: it never moves a frequency onto a channel
%   (Nick, 2026-12-17: "Do not force original frequencies onto current
%   channels"). FDR doesn't use the result.
%
%   freq_mhz, bw_mhz    columns of the same length (MHz); NaN is no match
%   channel_table_file  CSV with columns channel_id, freq_mhz (center),
%                       bandwidth_mhz, pair_freq_mhz, source_table, and
%                       source_issue; one row per center and bandwidth
%
%   channel_match  "channel"      center and bandwidth match (0.001 MHz)
%                  "center_only"  the center matches, the bandwidth doesn't
%                  "none"         no channel has that center
%   channel_id     the channel for "channel"; "" otherwise, because one
%                  center can belong to channels of several bandwidths
%
%   Errors: p2p:ChannelTable (missing file or column, no rows, a value that isn't a
%   number, a blank ID, or a center and bandwidth listed twice).
%
%   Built-ins: ismembertol, readtable.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    freq_mhz (:, 1) double
    bw_mhz (:, 1) double {mustBeEqualLength(freq_mhz, bw_mhz)}
    channel_table_file (1, 1) string
end
if ~isfile(channel_table_file)
    error("p2p:ChannelTable", "Channel table %s not found.", channel_table_file);
end
need = ["channel_id", "freq_mhz", "bandwidth_mhz", "pair_freq_mhz", "source_table", "source_issue"];
io = detectImportOptions(channel_table_file, TextType="string", Delimiter=",");
missing_cols = setdiff(need, string(io.VariableNames), "stable");
if ~isempty(missing_cols)
    error("p2p:ChannelTable", "Channel table %s is missing column(s): %s.", channel_table_file, strjoin(missing_cols, ", "));
end
io = setvartype(io, need([1 4 5 6]), "string");
io = setvartype(io, need(2:3), "double");
t = readtable(channel_table_file, io);
ch = [t.freq_mhz, t.bandwidth_mhz];
if isempty(ch)
    error("p2p:ChannelTable", "Channel table %s has no channels.", channel_table_file);
end
pair = strtrim(t.pair_freq_mhz);
if any(isnan(str2double(pair)) & ~ismissing(pair) & pair ~= "")
    error("p2p:ChannelTable", "Channel table %s has a pair_freq_mhz that isn't a number.", channel_table_file);
end
if any(~isfinite(ch) | ch <= 0, "all") || any(ismissing(t.channel_id) | strtrim(t.channel_id) == "")
    error("p2p:ChannelTable", "Channel table %s has a blank channel_id, or a frequency or bandwidth that isn't a positive number.", channel_table_file);
end
if height(unique(ch, "rows")) < height(ch)
    error("p2p:ChannelTable", "Channel table %s lists a center and bandwidth more than once.", channel_table_file);
end

tol = 0.001;   % MHz
channel_id = strings(numel(freq_mhz), 1);
channel_match = repmat("none", numel(freq_mhz), 1);
ok = isfinite(freq_mhz);
if ~any(ok)
    return
end
channel_match(ok & ismembertol(freq_mhz, t.freq_mhz, tol, DataScale=1)) = "center_only";
ok = ok & isfinite(bw_mhz);
[hit, row] = ismembertol([freq_mhz, bw_mhz], ch, tol, ByRows=true, DataScale=[1 1]);
hit = hit & ok;
channel_match(hit) = "channel";
channel_id(hit) = strtrim(t.channel_id(row(hit)));
end

function mustBeEqualLength(a, b)
% Stop when the two inputs have different lengths
if numel(a) ~= numel(b)
    error("p2p:ChannelTable", "freq_mhz and bw_mhz need one value for each receiver (%d and %d).", numel(a), numel(b));
end
end
