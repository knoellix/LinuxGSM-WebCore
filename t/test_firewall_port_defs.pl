#!/usr/bin/perl
# t/test_firewall_port_defs.pl — firewall_ports meta + TS3 INI keys
use strict;
use warnings;
use Test::More tests => 23;
use File::Temp qw(tempdir);
use FindBin qw($Bin);

require "$Bin/stubs.pl";
our $module_root;
$module_root = "$Bin/../src";

require "$Bin/../src/lib/games_meta.pl";
require "$Bin/../src/lib/config_editor.pl";

my @ts3 = get_firewall_port_defs('ts3server');
is(scalar @ts3, 6, 'ts3server declares six firewall ports');
is(get_game_live_log_path('ts3server'), 'log/console/ts3server-console.log',
    'ts3server live log is the LGSM console log');
is(get_game_sandbox_path('ts3server'), '',
    'ts3server has no world-settings tab');
is(get_game_sandbox_path('pwserver'), '',
    'palworld ini does not invent a SandboxVars path');
is(get_game_config_label('ts3server', 'de'), 'Servereinstellungen',
    'ts3server config tab is named server settings');
like(get_game_config_notice('ts3server', 'de'), qr/ts3server\.ini/,
    'ts3server config notice names ts3server.ini');
my %ts3_labels = map { $_->{'key'} => $_->{'label_de'} } get_game_config_fields('ts3server');
is($ts3_labels{'machine_id'}, 'Maschinen-ID',
    'ts3server machine_id has a German label');

my %by_key = map { $_->{'key'} => $_ } @ts3;
is($by_key{'default_voice_port'}{'proto'}, 'udp', 'TS3 voice is UDP');
is($by_key{'default_voice_port'}{'source'}, 'game_config', 'TS3 voice is read from game config');
is($by_key{'default_voice_port'}{'optional'}, 0, 'TS3 voice is required');
is($by_key{'filetransfer_port'}{'proto'}, 'tcp', 'TS3 file transfer is TCP');
is($by_key{'query_port'}{'optional'}, 1, 'TS3 ServerQuery raw is optional');
is($by_key{'query_https_port'}{'default'}, '10443', 'TS3 HTTPS default is 10443');

my @ts3_short = get_firewall_port_defs('ts3');
is(scalar @ts3_short, 6, 'LGSM shortname ts3 resolves to the same firewall ports');

my @mc = get_firewall_port_defs('mcserver');
ok(scalar @mc >= 1, 'mcserver falls back to LGSM port fields');
is($mc[0]{'source'}, 'lgsm', 'fallback ports come from LGSM config');
is($mc[0]{'proto'}, 'both', 'fallback ports open tcp+udp');

my $dir = tempdir(CLEANUP => 1);
my $ini = "$dir/ts3server.ini";
open(my $fh, '>', $ini) or die $!;
print {$fh} "default_voice_port=9191\n";
print {$fh} "filetransfer_port=30033\n";
print {$fh} "query_port=10011\n";
print {$fh} "query_ssh_port=10022\n";
print {$fh} "query_http_port=10080\n";
print {$fh} "query_https_port=10443\n";
close $fh;

my $raw = read_game_config_raw($ini);
my ($vals) = parse_game_config_values('ts3server', $ini, $raw);
is($vals->{'default_voice_port'}, '9191', 'saved TS3 voice port is read from ts3server.ini');
is($vals->{'filetransfer_port'}, '30033', 'saved TS3 file transfer port is read from ts3server.ini');
is($vals->{'query_http_port'}, '10080', 'saved TS3 HTTP query port is read from ts3server.ini');

open(my $cgi, '<', "$Bin/../src/manage.cgi") or die $!;
my $src = do { local $/; <$cgi> };
close $cgi;
like($src, qr/fw_sel/, 'manage firewall form posts selected ports');
like($src, qr/manage_fw_save_ports_hint/, 'manage firewall UI uses the save-ports hint');
like($src, qr/_manage_read_game_config_ports/, 'manage collects ports from the game config');
