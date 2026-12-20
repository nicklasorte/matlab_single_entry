classdef test_pathloss_chunk_cache_rev1 < matlab.unittest.TestCase
    %TEST_PATHLOSS_CHUNK_CACHE_REV1 Write-once chunk cache for part 1 (PLAN_part1_rev17.md).
    %   A fake loss function stands in for ITM (no terrain): loss =
    %   100 + 10*lat - lon/1000 + height + reliability/1000, with full double
    %   bits; mode = round(height) for checks on mode codes. It counts calls
    %   and paths in a file and can fail on a given call.
    %   Run with: runtests('test_pathloss_chunk_cache_rev1')

    properties
        Tmp
        Sig = struct(FreqMHz=7125, reliability=[10 50], engine="fake")
        Rx = [38.5 -98.5 30]
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
        end
    end

    methods
        function fn = fake(tc, fail_on_call)
            if nargin < 2, fail_on_call = 0; end
            count_file = fullfile(tc.Tmp, "count.mat");
            fn = @(t, r) test_pathloss_chunk_cache_rev1.fake_loss(t, r, count_file, fail_on_call);
        end
        function c = count(tc)
            f = fullfile(tc.Tmp, "count.mat"); c = struct(calls=0, paths=0);
            if isfile(f), c = load(f); end
        end
        function reset(tc)
            f = fullfile(tc.Tmp, "count.mat"); if isfile(f), delete(f); end
        end
        function [res, info] = cached(tc, tx, varargin)
            [res, info] = pathloss_chunk_cache_rev1(1, tx, repmat(tc.Rx, size(tx, 1), 1), tc.Sig, tc.Tmp, ...
                "compute_fn", tc.fake(), "cache_name", "rx_1", varargin{:});
        end
        function files = chunk_files(tc)
            files = dir(fullfile(tc.Tmp, "pathloss_*", "**", "chunk_*.mat"));
        end
    end

    methods (Static)
        function [L, E, M] = fake_loss(t, r, count_file, fail_on_call)
            if count_file ~= ""            % no counter on pool workers (they'd share the file)
                c = struct(calls=0, paths=0);
                if isfile(count_file), c = load(count_file); end
                c.calls = c.calls + 1; c.paths = c.paths + size(t, 1);
                save(count_file, "-struct", "c");
                if fail_on_call == c.calls, error("fake:fail", "planned failure"); end
            end
            L = 100 + 10*t(:, 1) - t(:, 2)/1000 + t(:, 3) + [10 50]/1000 + pi*1e-9;   % N by 2, full double bits
            E = NaN(size(t, 1), 2);
            M = round(t(:, 3));
            assert(all(r(:, 1) == r(1, 1)));
        end
        function tx = points(n, offset)
            if nargin < 2, offset = 0; end
            k = (0:n-1).';
            tx = [38 + mod(k*0.6180339887, 1) + offset, -99 + mod(k*0.4142135623, 1), 25 + mod(k, 3)];
        end
        function L = expected(tx)
            L = 100 + 10*tx(:, 1) - tx(:, 2)/1000 + tx(:, 3) + [10 50]/1000 + pi*1e-9;
        end
    end

    methods (Test)
        function first_call_writes_24_to_64_chunks_once(tc)
            % 5,000 paths: ceil(5000/1000) = 5, so max(5, 24) = 24 chunks, each written once
            tx = tc.points(5000);
            [res, info] = tc.cached(tx);
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)), "loss isn't bit-exact");
            tc.verifyEqual(info.n_computed, 5000);
            tc.verifyEqual(numel(tc.chunk_files()), 24);
            tc.verifyEqual(info.n_files_written, 24);
            tc.verifyFalse(any(res.from_cache));
            % 100,000 paths: ceil(100000/1000) = 100, capped at 64 chunks
            tc.reset();
            tx = tc.points(100000, 2);
            [~, info] = tc.cached(tx);
            tc.verifyEqual(info.n_files_written, 64);
        end

        function second_call_reads_everything(tc)
            tx = tc.points(3000);
            tc.cached(tx);
            before = tc.chunk_files();
            tc.reset();
            [res, info] = tc.cached(tx);
            tc.verifyEqual(tc.count().calls, 0);
            tc.verifyEqual(info.n_computed, 0);
            tc.verifyEqual(info.n_files_written, 0);
            tc.verifyTrue(all(res.from_cache));
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)));
            after = tc.chunk_files();
            tc.verifyEqual(sort(string({after.name})), sort(string({before.name})));
            tc.verifyEqual(sort([after.datenum]), sort([before.datenum]), "an existing chunk file was rewritten");
        end

        function moved_points_only(tc)
            % 10 % of 3,000 points moved: 300 paths computed, in 24 new files
            tx = tc.points(3000);
            tc.cached(tx);
            before = tc.chunk_files();
            tx2 = tx; k = 1:10:3000; tx2(k, 1) = tx2(k, 1) + 0.002;
            tc.reset();
            [res, info] = tc.cached(tx2);
            tc.verifyEqual(tc.count().paths, 300);
            tc.verifyEqual(info.n_files_written, 24);
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx2)));
            tc.verifyEqual(numel(tc.chunk_files()), numel(before) + 24);
        end

        function full_precision_round_trip(tc)
            % Loss and keys come back bit for bit, from the file
            tx = tc.points(500);
            tc.cached(tx);
            [res, ~] = tc.cached(tx);
            tc.verifyTrue(all(res.from_cache));
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)));
            f = tc.chunk_files(); S = load(fullfile(f(1).folder, f(1).name));
            tc.verifyClass(S.key, "double"); tc.verifyClass(S.loss_db, "double"); tc.verifyClass(S.mode_code, "uint16");
        end

        function sentinel_modes_survive(tc)
            % Mode 999 and 333 are stored and returned unchanged (uint8 would clip them)
            tx = tc.points(30); tx(5, 3) = 999; tx(6, 3) = 333;
            tc.cached(tx);
            [res, ~] = tc.cached(tx);
            tc.verifyEqual(res.mode_code([5 6]), [999; 333]);
        end

        function settings_and_receiver_separate_caches(tc)
            tx = tc.points(100);
            tc.cached(tx);
            tc.Sig.FreqMHz = 7300;                     % new settings: new folder
            tc.cached(tx);
            tc.Rx = [38.6 -98.4 30];                   % new receive point: new folder
            tc.cached(tx);
            tc.verifyEqual(numel(dir(fullfile(tc.Tmp, "pathloss_*"))), 3);
            rx2 = repmat(tc.Rx, 100, 1); rx2(7, 1) = 38.7;
            tc.verifyError(@() pathloss_chunk_cache_rev1(1, tx, rx2, tc.Sig, tc.Tmp, compute_fn=tc.fake()), ...
                "p2p:ChunkCache");
        end

        function crash_resumes(tc)
            % 2,400 paths in 24 chunks of 100; the fake fails on call 3 (serial).
            % Chunks 1 and 2 are on disk; the rerun computes the other 2,200.
            tx = tc.points(2400);
            tc.verifyError(@() pathloss_chunk_cache_rev1(1, tx, repmat(tc.Rx, 2400, 1), tc.Sig, tc.Tmp, ...
                compute_fn=tc.fake(3), cache_name="rx_1"), "fake:fail");
            tc.verifyEqual(numel(tc.chunk_files()), 2);
            tc.reset();
            [res, info] = tc.cached(tx);
            tc.verifyEqual(info.n_computed, 2200);
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)));
        end

        function late_server_builds_same_chunks(tc)
            % Another server is mid-run: 2 of its 24 chunks are on disk.
            % A server that starts now must build the same 24 chunks (same
            % file names), so it skips those 2 and the first server skips
            % the ones this one saves. Expected: the 22 names it writes plus
            % the 2 on disk equal the 24 names a clean run writes.
            tx = tc.points(2400);
            tc.verifyError(@() pathloss_chunk_cache_rev1(1, tx, repmat(tc.Rx, 2400, 1), tc.Sig, tc.Tmp, ...
                compute_fn=tc.fake(3), cache_name="rx_1"), "fake:fail");
            tc.reset();
            [~, info] = tc.cached(tx);
            tc.verifyEqual(info.n_files_written, 22);
            late = sort(string({tc.chunk_files().name}));
            clean_dir = fullfile(tc.Tmp, "clean");
            mkdir(clean_dir);
            pathloss_chunk_cache_rev1(1, tx, repmat(tc.Rx, 2400, 1), tc.Sig, clean_dir, ...
                compute_fn=tc.fake(), cache_name="rx_1");
            d = dir(fullfile(clean_dir, "pathloss_*", "chunk_*.mat"));
            tc.verifyEqual(late, sort(string({d.name})));
        end

        function partial_chunk_from_other_server(tc)
            % Another server saved a chunk under this chunk's name holding
            % only some of its paths. The missing paths are computed, and
            % the result is still bit-exact.
            tx = tc.points(240);                     % 24 chunks of 10
            [~, info] = tc.cached(tx);
            files = tc.chunk_files();
            f = fullfile(files(1).folder, files(1).name);
            S = load(f); S.key = S.key(1:4, :); S.loss_db = S.loss_db(1:4, :); S.mode_code = S.mode_code(1:4);
            delete(f); save(f, "-struct", "S");
            others = setdiff(string({files.name}), files(1).name);
            for k = 1:numel(others), delete(fullfile(files(1).folder, others(k))); end
            tc.reset();
            [res, info] = tc.cached(tx);
            tc.verifyEqual(info.n_computed, 236);       % 240 - 4 on disk
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)));
            % 23 chunks x 10 = 230 paths; the short chunk's file exists, so it
            % is skipped, and its 6 missing paths are computed after assembly
            tc.verifyEqual(tc.count().paths, 230 + 6);
            tc.verifyEqual(tc.count().calls, 23 + 1);
            tc.verifyEqual(info.n_files_written, 23 + 1);
        end

        function duplicates_and_small_inputs(tc)
            % Repeated rows are computed once; 10 unique paths make 10 chunks (fewer than 24)
            tx = tc.points(10); tx = [tx; tx(1:3, :)];
            [res, info] = tc.cached(tx);
            tc.verifyEqual(info.n_unique, 10);
            tc.verifyEqual(tc.count().paths, 10);
            tc.verifyEqual(info.n_files_written, 10);
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)));
            [~, info] = tc.cached(zeros(0, 3));           % no rows: nothing to do
            tc.verifyEqual(info.n_rows, 0);
        end

        function duplicate_files_are_harmless(tc)
            % Two copies of the same paths on disk (two servers): results unchanged
            tx = tc.points(200);
            tc.cached(tx);
            f = tc.chunk_files();
            copyfile(fullfile(f(1).folder, f(1).name), fullfile(f(1).folder, "chunk_copy.mat"));
            [res, info] = tc.cached(tx);
            tc.verifyEqual(info.n_computed, 0);
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)));
        end

        function other_settings_in_folder_rejected(tc)
            % A chunk file whose settings don't match its folder stops the run
            tx = tc.points(100);
            tc.cached(tx);
            f = tc.chunk_files(); S = load(fullfile(f(1).folder, f(1).name));
            S.sig_json = "{""other"":1}"; save(fullfile(f(1).folder, f(1).name), "-struct", "S");
            tc.verifyError(@() tc.cached(tx), "p2p:ChunkCache");
        end

        function parallel_equals_serial(tc)
            pool = gcp("nocreate");
            tc.assumeNotEmpty(pool, "No parallel pool open");
            parfevalOnAll(pool, @addpath, 0, fileparts(which("pathloss_chunk_cache_rev1")), fileparts(mfilename("fullpath")));
            tx = tc.points(3000);
            fn = @(t, r) test_pathloss_chunk_cache_rev1.fake_loss(t, r, "", 0);
            [res_p, info] = pathloss_chunk_cache_rev1(1, tx, repmat(tc.Rx, 3000, 1), tc.Sig, tc.Tmp, ...
                compute_fn=fn, cache_name="rx_1", parallel=true);
            tc.verifyEqual(info.n_files_written, 24);
            tc.verifyTrue(isequal(res_p.loss_db, tc.expected(tx)));
        end

        function two_callers(tc)
            pool = gcp("nocreate");
            tc.assumeNotEmpty(pool, "No parallel pool open");
            parfevalOnAll(pool, @addpath, 0, fileparts(which("pathloss_chunk_cache_rev1")), fileparts(mfilename("fullpath")));
            tx = tc.points(3000);
            rx = repmat(tc.Rx, 3000, 1);
            fn = @(t, r) test_pathloss_chunk_cache_rev1.fake_loss(t, r, "", 0);
            f(1) = parfeval(pool, @pathloss_chunk_cache_rev1, 2, 1, tx, rx, tc.Sig, tc.Tmp, compute_fn=fn, cache_name="rx_1");
            f(2) = parfeval(pool, @pathloss_chunk_cache_rev1, 2, 1, tx, rx, tc.Sig, tc.Tmp, compute_fn=fn, cache_name="rx_1");
            wait(f);
            tc.verifyEmpty([f.Error]);
            [res, info] = tc.cached(tx);
            tc.verifyEqual(info.n_computed, 0);
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)));
            tc.verifyEmpty(dir(fullfile(tc.Tmp, "**", "*.part_*")));
        end
        function partition_files_read_first(tc)
            % Milestone 2: when this call's own chunk files cover every path,
            % only they are read. Part 0 moves 10% of the points (24 new
            % files, 300 paths), then moves them back: the original 24 files
            % hold every path, so 24 files are read, not 48.
            tx = tc.points(3000);
            tc.cached(tx);                                    % 24 files, 3,000 paths
            tx2 = tx; k = 1:10:3000; tx2(k, 1) = tx2(k, 1) + 0.002;
            [~, info] = tc.cached(tx2);                       % 24 more, 300 paths
            tc.verifyEqual(info.n_files_read, 24);            % its own files don't exist yet: the 24 old ones
            tc.reset();
            [res, info] = tc.cached(tx);
            tc.verifyEqual(info.n_computed, 0);
            tc.verifyEqual(info.n_files_read, 24);            % not 48
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)));
        end

        function temp_files_never_read(tc)
            % RT-01: a temporary file from another server's save in progress
            % isn't read. Expected: the call succeeds and reads the 24 chunks.
            tx = tc.points(240);
            tc.cached(tx);
            f = tc.chunk_files();
            fid = fopen(fullfile(f(1).folder, ".tmp_" + string(java.util.UUID.randomUUID()) + "_chunk_abc.tmp"), "w");
            fwrite(fid, uint8(1:200)); fclose(fid);
            [res, info] = tc.cached(tx);
            tc.verifyEqual(info.n_files_read, 24);
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)));
        end

        function corrupt_chunks_deleted_and_recomputed(tc)
            % RT-02 (Nick, 2026-12-19: delete corrupt files): 240 paths in 24
            % chunks of 10. One chunk is overwritten with garbage and one is
            % cut to 200 bytes (loads with no fields). Expected: no error,
            % 20 paths recomputed, results exact, both files readable again.
            tx = tc.points(240);
            tc.cached(tx);
            f = tc.chunk_files();
            a = fullfile(f(1).folder, f(1).name); b = fullfile(f(2).folder, f(2).name);
            fid = fopen(a, "w"); fwrite(fid, uint8(mod(1:5000, 251))); fclose(fid);
            bytes = fileread(b); fid = fopen(b, "w"); fwrite(fid, bytes(1:200)); fclose(fid);
            % A leftover old-style temporary name that matches chunk_*.mat
            fid = fopen(fullfile(f(1).folder, "chunk_dead.part_1.mat"), "w"); fwrite(fid, uint8(1:300)); fclose(fid);
            tc.reset();
            [res, info] = tc.cached(tx);
            tc.verifyEqual(tc.count().paths, 20);
            tc.verifyEqual(info.n_computed, 20);
            tc.verifyTrue(isequal(res.loss_db, tc.expected(tx)));
            tc.verifyFalse(isfile(fullfile(f(1).folder, "chunk_dead.part_1.mat")));
            tc.verifyTrue(isfield(load(a), "key"));
            tc.verifyTrue(isfield(load(b), "key"));
        end

        function chunk_order_unique_per_process(tc)
            % RT-03: two callers started together get different chunk orders
            % (a shuffle seed from the clock was the same in 38 of 40 trials)
            pool = gcp("nocreate");
            tc.assumeNotEmpty(pool, "No parallel pool open");
            parfevalOnAll(pool, @addpath, 0, fileparts(which("pathloss_chunk_cache_rev1")), fileparts(mfilename("fullpath")));
            fn = @(t, r) test_pathloss_chunk_cache_rev1.fake_loss(t, r, "", 0);
            tx = tc.points(2400); rx = repmat(tc.Rx, 2400, 1);
            d1 = fullfile(tc.Tmp, "a"); d2 = fullfile(tc.Tmp, "b"); mkdir(d1); mkdir(d2);
            f(1) = parfeval(pool, @pathloss_chunk_cache_rev1, 2, 1, tx, rx, tc.Sig, d1, compute_fn=fn);
            f(2) = parfeval(pool, @pathloss_chunk_cache_rev1, 2, 1, tx, rx, tc.Sig, d2, compute_fn=fn);
            [~, i1] = fetchOutputs(f(1)); [~, i2] = fetchOutputs(f(2));
            tc.verifyNotEqual(i1.chunk_order, i2.chunk_order);
        end

        function save_keeps_first_file(tc)
            % RT-04: neither the hard link nor the copy fallback replaces an
            % existing chunk. Expected: x stays 1, no temporary file is left.
            for use_link = [true false]
                file = fullfile(tc.Tmp, "chunk_x" + use_link + ".mat");
                x = 1; save(file, "x");
                wrote = save_chunk_once_rev1(file, struct(x=2), use_link);
                tc.verifyFalse(wrote);
                tc.verifyEqual(load(file).x, 1);
                file2 = fullfile(tc.Tmp, "chunk_y" + use_link + ".mat");
                tc.verifyTrue(save_chunk_once_rev1(file2, struct(x=3), use_link));
                tc.verifyEqual(load(file2).x, 3);
            end
            tc.verifyEmpty(dir(fullfile(tc.Tmp, ".tmp_*")));
        end

        function bad_modes_rejected(tc)
            % RT-05: NaN, negative, fractional, or over-65,535 modes stop the
            % run instead of being stored as other numbers
            tx = tc.points(30);
            bads = [NaN -1 2.5 70000];
            for k = 1:numel(bads)
                bad = bads(k);
                fn = @(t, r) deal(repmat(100, size(t, 1), 2), NaN(size(t, 1), 2), repmat(bad, size(t, 1), 1));
                tc.verifyError(@() pathloss_chunk_cache_rev1(1, tx, repmat(tc.Rx, 30, 1), tc.Sig, ...
                    fullfile(tc.Tmp, "m" + k), compute_fn=fn), "p2p:ChunkCache");
            end
        end

        function height_is_part_of_the_key(tc)
            % RT-06: same latitude and longitude, two heights. Expected: two
            % unique paths, loss differs by 15 dB (fake adds height), and a
            % cached 25 m path isn't reused for 40 m.
            p = tc.points(1);
            [~, info] = tc.cached([p(1:2) 25]);
            tc.verifyEqual(info.n_computed, 1);
            tc.reset();
            [res, info] = tc.cached([p(1:2) 25; p(1:2) 40]);
            tc.verifyEqual(info.n_unique, 2);
            tc.verifyEqual(info.n_computed, 1);
            tc.verifyEqual(res.loss_db(2, :) - res.loss_db(1, :), [15 15], AbsTol=1e-9);
        end

        function stop_when_point_is_finished(tc)
            % Milestone 2 (rev14's tf_stop_subchunk): stop_fn turns true after
            % the first chunk (another server finished the point). Expected:
            % one chunk of 10 computed, the other 23 skipped, info.stopped.
            tx = tc.points(240);
            flag = fullfile(tc.Tmp, "done.flag");
            count_file = fullfile(tc.Tmp, "count.mat");
            fn = @(t, r) test_pathloss_chunk_cache_rev1.fake_then_flag(t, r, count_file, flag);
            [~, info] = pathloss_chunk_cache_rev1(1, tx, repmat(tc.Rx, 240, 1), tc.Sig, tc.Tmp, ...
                compute_fn=fn, stop_fn=@() isfile(flag));
            tc.verifyTrue(info.stopped);
            tc.verifyEqual(tc.count().paths, 10);
            tc.verifyEqual(info.n_files_written, 1);
        end
    end

    methods (Static)
        function [L, E, M] = fake_then_flag(t, r, count_file, flag)
            [L, E, M] = test_pathloss_chunk_cache_rev1.fake_loss(t, r, count_file, 0);
            fid = fopen(flag, "w"); fclose(fid);
        end
    end
end
