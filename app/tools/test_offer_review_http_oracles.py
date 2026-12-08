"""Pure offer-review original-identity/flag-only controls; no server on import."""
import copy
import unittest
from test_offer_review_http import validate_review, digest, classify_memory_fatal, is_fixture_server

CANONICAL = ['career-offer-review', 1, 1, 7, '00000000-abcd-4000-8000-000000230001', 12, '00000000-abcd-4000-8000-000000200005', '00000000-abcd-4000-8000-000000200006', ['O-1']]
INTENT_SHA256 = '9302f669e8bf71bc61f80342198cb8edd7d902d2cddf5ab8acfe19a9a21b6c9a'


def fixture():
    before={'career':{'id':7,'version':12},'state':{'football':{'human_club_key':0,'clubs':{'0':{'name':'My Club'},'4':{'name':'Harbour'},'5':{'name':'Other'}},'calendar':{'tick':3,'stage':'pre-season'},'players':[{'player_key':2,'club_key':0}],'economy':{'cash_minor_units':10000,'ledger':[{'amount':100}],'incoming_offers':[{'offer_key':'O-1','player_key':2,'club_key':4,'amount_minor_units':500,'status':'pending'}]}}}}
    economy={'incoming_offers':[{'offer_key':'O-1','selection_key':2,'club_name':'Harbour','amount_minor_units':500,'status':'pending'}]}
    effect={'source_match_operation_id':CANONICAL[6],'weekly_operation_id':CANONICAL[7],'offer_keys':['O-1'],'reviewed_offers':[{'offer_key':'O-1','selection_key':2,'club_name':'Harbour','amount_minor_units':500,'status':'pending','reviewed':True}],'pending_offer_count':1,'unreviewed_pending_offer_count':0}
    receipt={'schema_version':1,'family':'career-offer-review','account_id':1,'career_id':7,'operation_id':CANONICAL[4],'intent_sha256':INTENT_SHA256,'expected_version':12,'result_version':13,'status':'completed','effect':effect,'completed_at':'2026-12-08T00:00:00.000000Z'}
    after=copy.deepcopy(before);after['career']['version']=13;after['state']['football']['economy']['incoming_offers'][0]['reviewed']=True
    return before,economy,receipt,after


class OfferReviewOracleTest(unittest.TestCase):
    def test_literal_original_accepts_only_flag_changes(self):
        value=validate_review(CANONICAL,*fixture())
        self.assertEqual({'reviewed_offer_count':1,'pending_offer_count':1,'only_reviewed_flags_changed':True},value)

    def test_scope_nonce_versions_digest_and_shape_reject(self):
        for key,value in [('schema_version',True),('family','career-club-decision'),('account_id',True),('career_id',8),('operation_id',CANONICAL[4].upper()),('expected_version',12.0),('result_version',14),('intent_sha256','0'*64),('status','not_observed'),('completed_at','2026-02-30T00:00:00.000000Z'),('extra',1)]:
            args=fixture();args[2][key]=value
            with self.subTest(key=key),self.assertRaises((AssertionError,ValueError)):validate_review(CANONICAL,*args)

    def test_effect_source_weekly_keys_descriptors_counts_reject(self):
        for key,value in [('source_match_operation_id',CANONICAL[7]),('weekly_operation_id',CANONICAL[6]),('offer_keys',['O-2']),('pending_offer_count',True),('unreviewed_pending_offer_count',False),('extra',1)]:
            args=fixture();args[2]['effect'][key]=value
            with self.subTest(key=key),self.assertRaises(AssertionError):validate_review(CANONICAL,*args)
        for key,value in [('offer_key','O-2'),('selection_key',True),('club_name','Other'),('amount_minor_units',500.0),('status','accepted'),('reviewed',1),('extra',1)]:
            args=fixture();args[2]['effect']['reviewed_offers'][0][key]=value
            with self.subTest(key=key),self.assertRaises(AssertionError):validate_review(CANONICAL,*args)

    def test_whole_state_mutations_and_unchanged_review_reject(self):
        for mutation in ['missing-flag','false-flag','null-raw','status','price','money','ledger','calendar','player','extra-offer']:
            args=fixture();world=args[3]['state']['football'];offer=world['economy']['incoming_offers'][0]
            if mutation=='missing-flag':del offer['reviewed']
            if mutation=='false-flag':offer['reviewed']=False
            if mutation=='null-raw':args[0]['state']['football']['economy']['incoming_offers'][0]['reviewed']=None
            if mutation=='status':offer['status']='accepted'
            if mutation=='price':offer['amount_minor_units']=501
            if mutation=='money':world['economy']['cash_minor_units']=9999
            if mutation=='ledger':world['economy']['ledger'][0]['amount']=101
            if mutation=='calendar':world['calendar']['tick']=4
            if mutation=='player':world['players'][0]['club_key']=4
            if mutation=='extra-offer':world['economy']['incoming_offers'].append(copy.deepcopy(offer))
            with self.subTest(mutation=mutation),self.assertRaises(AssertionError):validate_review(CANONICAL,*args)

    def test_inbox_canonical_order_and_strict_raw_flags_reject(self):
        for flag in [None,0,1,'false','true']:
            args=fixture();args[1]['incoming_offers'][0]['reviewed']=flag
            with self.subTest(flag=flag),self.assertRaises(AssertionError):validate_review(CANONICAL,*args)
        for keys in [[],['O-1','O-1'],[True],['O/1'],['x'*51]]:
            canonical=copy.deepcopy(CANONICAL);canonical[8]=keys
            with self.subTest(keys=keys),self.assertRaises(AssertionError):validate_review(canonical,*fixture())


    def test_complete_order_and_unselected_review_flag_are_bound(self):
        args=fixture();canonical=copy.deepcopy(CANONICAL)
        args[0]['state']['football']['players'].append({'player_key':3,'club_key':0});args[3]['state']['football']['players'].append({'player_key':3,'club_key':0})
        raw2={'offer_key':'O-2','player_key':3,'club_key':5,'amount_minor_units':700,'status':'pending','reviewed':True}
        public2={'offer_key':'O-2','selection_key':3,'club_name':'Other','amount_minor_units':700,'status':'pending','reviewed':True}
        args[0]['state']['football']['economy']['incoming_offers'].append(copy.deepcopy(raw2))
        args[3]['state']['football']['economy']['incoming_offers'].append(copy.deepcopy(raw2))
        args[1]['incoming_offers'].append(copy.deepcopy(public2));args[2]['effect']['pending_offer_count']=2
        validate_review(canonical,*args)
        bad=copy.deepcopy(args);bad[3]['state']['football']['economy']['incoming_offers'][1]['reviewed']=False
        with self.assertRaises(AssertionError):validate_review(canonical,*bad)
        del args[0]['state']['football']['economy']['incoming_offers'][1]['reviewed']
        del args[1]['incoming_offers'][1]['reviewed']
        canonical[8]=['O-1','O-2'];args[2]['effect']['offer_keys']=copy.deepcopy(canonical[8])
        args[2]['effect']['reviewed_offers'].append(public2);args[2]['intent_sha256']=digest('career-offer-review:v1',canonical)
        validate_review(canonical,*args)
        canonical[8].reverse();args[2]['effect']['offer_keys'].reverse();args[2]['effect']['reviewed_offers'].reverse()
        args[2]['intent_sha256']=digest('career-offer-review:v1',canonical)
        with self.assertRaises(AssertionError):validate_review(canonical,*args)

    def test_omitted_raw_offer_and_forged_public_descriptors_reject(self):
        args=fixture();extra={'offer_key':'O-2','player_key':3,'club_key':5,'amount_minor_units':700,'status':'pending'}
        args[0]['state']['football']['economy']['incoming_offers'].append(copy.deepcopy(extra))
        args[3]['state']['football']['economy']['incoming_offers'].append(copy.deepcopy(extra))
        with self.assertRaises(AssertionError):validate_review(CANONICAL,*args)
        for key,value in [('selection_key',9),('club_name','Fake buyer'),('amount_minor_units',600)]:
            args=fixture();args[1]['incoming_offers'][0][key]=value;args[2]['effect']['reviewed_offers'][0][key]=value
            with self.subTest(key=key),self.assertRaises(AssertionError):validate_review(CANONICAL,*args)

    def test_memory_diagnostic_discards_nonmatching_and_private_paths(self):
        self.assertIsNone(classify_memory_fatal(b'private auth or provider text must be discarded'))
        line=b'PHP Fatal error: Allowed memory size of 134217728 bytes exhausted (tried to allocate 20480 bytes) in /private/path/OfferReviewProjection.php on line 73'
        self.assertEqual({'event':'php_memory_exhausted','limit_bytes':134217728,'allocation_bytes':20480,'file':'OfferReviewProjection.php','line':73},classify_memory_fatal(line))

    def test_fixture_stderr_capture_is_exact_for_default_and_512M_server(self):
        for command in [['php','-S','127.0.0.1:18856','/test/session_probe.php'],['php','-d','memory_limit=512M','-S','127.0.0.1:18856','/test/session_probe.php']]:self.assertTrue(is_fixture_server(command,18856))
        for command in [['php','-r','private-control'],['php','-S','127.0.0.1:18857','/test/session_probe.php'],['php','-S','127.0.0.1:18856','/test/other.php'],['php','-d','memory_limit=999M','-S','127.0.0.1:18856','/test/session_probe.php']]:self.assertFalse(is_fixture_server(command,18856))

if __name__=='__main__':unittest.main()
