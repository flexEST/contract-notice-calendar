use strict;
use warnings;
use Test::More;
use File::Temp qw(tempfile);
use IPC::Open3;
use Symbol qw(gensym);
use JSON::PP qw(encode_json decode_json);
sub cli {
    my ($fixture) = @_;
    my ($file,$name)=tempfile(UNLINK=>1);
    print {$file} encode_json($fixture); close $file;
    my $err=gensym; my $pid=open3(my $in,my $out,$err,$^X,'notice.pl',$name); close $in;
    my ($stdout,$stderr); {local $/; $stdout=<$out>//''; $stderr=<$err>//'';}
    waitpid($pid,0); return ($?>>8,$stdout,$stderr);
}
sub input {
    my (%custom)=@_;
    return {weekend=>[qw(sat sun)],holidays=>[],notices=>[{id=>'one',event=>'2024-03-01',offset=>-1,unit=>'calendar',roll=>'none',%custom}]};
}
my ($status,$output,$error)=cli(input());
is($status,0,'accepted leap transition');
is(decode_json($output)->[0]{notice_date},'2024-02-29','leap day');
($status,$output,$error)=cli(input(event=>'2023-02-29'));
is($status,2,'impossible date rejected');
is($output,'','invalid input returns no partial output');
my $d=input(event=>'2026-12-24',offset=>1,unit=>'business');
$d->{holidays}=['2026-12-25'];
($status,$output,$error)=cli($d);
is(decode_json($output)->[0]{notice_date},'2026-12-28','positive business days skip holiday and weekend');
$d=input(event=>'2026-12-28',offset=>-1,unit=>'business');
$d->{holidays}=['2026-12-25'];
($status,$output,$error)=cli($d);
is(decode_json($output)->[0]{notice_date},'2026-12-24','negative business days skip holiday and weekend');
($status,$output,$error)=cli(input(event=>'2026-12-26',offset=>0,roll=>'next'));
is(decode_json($output)->[0]{rolled_days},2,'zero offset rolls separately');
($status,$output,$error)=cli(input(event=>'2026-12-26',offset=>0,roll=>'previous'));
is(decode_json($output)->[0]{notice_date},'2026-12-25','previous roll');
$d=input(); push @{$d->{notices}},{%{$d->{notices}[0]}};
($status,$output,$error)=cli($d);
is($status,2,'duplicate ID rejected');
is($output,'','duplicate after a valid row returns no partial output');
($status,$output,$error)=cli(input(event=>'2099-12-31',offset=>1));
is($status,2,'window overflow rejected');
$d=input(); $d->{weekend}=[qw(sun mon tue wed thu fri sat)];
($status,$output,$error)=cli($d);
is($status,2,'closed calendar rejected');
done_testing;
