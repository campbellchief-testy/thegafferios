"""Synthetic public oracle controls; importing/running never starts a server."""
import copy
import unittest
from test_fourth_friendly_http import validate_match, digest, strict

EFFECT = {'report_version': 2, 'fixture_index': -1, 'fixture_date': '2026-08-08', 'competition': 'Pre-season friendly', 'competition_round': 4, 'home_club': 'Harbour', 'away_club': 'MyClub', 'home_goals': 1, 'away_goals': 0, 'penalties': None, 'engine_version': 'spatial_v1', 'final_seed': 6060, 'home_club_key': 52, 'away_club_key': 0, 'action_count': 4, 'action_ids_sha256': '41dc801a841dc476468ed88f90476731cf8f15bf20260df7962e4f58729ccdb1', 'report_identity_sha256': '03a6f8a2fcec9fe1a1e1d2f1dcda0ed0d4a80154ab5eb6628acaa51fdf260a5b'}
CANONICAL = ['career-match', 1, 1, 7, '01234567-89ab-4cde-8fab-0123456789ad', 12, -1, 'full', '4-4-2-standard', [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10], [11, 12, 13, 14, 15], ['stay-back', 'keep-ball', 'short-passes', 'avoid-injury', 'half-pitch', 'play-safe', 'zonal'], [], []]


def fixture():
    effect=copy.deepcopy(EFFECT)
    expected={key:effect[key] for key in ['home_club_key','away_club_key','home_club','away_club','fixture_date']}
    full={key:value for key,value in effect.items() if key not in ['home_club_key','away_club_key','report_version','action_count','action_ids_sha256','report_identity_sha256']}
    full['timeline']=[{'action_id':f'A{i:03d}','minute':i,'commentary':'Synthetic action.'} for i in range(1,5)]
    full['frames']=[{'synthetic':True}]
    receipt={'schema_version':1,'family':'career-match','account_id':1,'career_id':7,'operation_id':CANONICAL[4],'intent_sha256':'a3f9526b89f4d6b94c078f7b7363c57fbf0411a4d1bf8765d8cba39d21dbd0ed','expected_version':12,'result_version':13,'status':'completed','effect':effect,'completed_at':'2026-12-08T00:00:00.000000Z'}
    summary={key:receipt[key] for key in ['schema_version','account_id','career_id','operation_id','intent_sha256','expected_version','result_version']}
    summary.update(representation='compact',effect=copy.deepcopy(effect),timeline=copy.deepcopy(full['timeline']))
    return expected,full,receipt,summary


class FourthHTTPOracleTest(unittest.TestCase):
    def test_synthetic_golden_positive_matches_exact_identity_without_network(self):
        expected,full,receipt,summary=fixture()
        result=validate_match(CANONICAL,expected,full,receipt,summary)
        self.assertEqual(EFFECT['report_identity_sha256'],result['report_identity_sha256'])
        self.assertEqual(4,result['action_count'])

    def test_scope_nonce_digest_version_and_extra_keys_are_rejected(self):
        for key,value in [('schema_version',True),('account_id',True),('career_id',8),('operation_id',CANONICAL[4].upper()),('intent_sha256','0'*64),('expected_version',True),('result_version',14),('status','not_observed'),('completed_at','2026-02-30T00:00:00.000000Z'),('unexpected',1)]:
            args=fixture();args[2][key]=value
            with self.subTest(field=key),self.assertRaises((AssertionError,ValueError)):
                validate_match(CANONICAL,*args)

    def test_bool_numeric_aliases_and_public_original_mismatch_are_rejected(self):
        for key in ['home_goals','final_seed','competition_round']:
            args=fixture();args[1][key]=True;args[2]['effect'][key]=True
            with self.subTest(field=key),self.assertRaises(AssertionError):
                validate_match(CANONICAL,*args)
        for key,value in [('fixture_date','2026-07-25'),('home_club','MyClub'),('away_club','Harbour')]:
            args=fixture();args[1][key]=value;args[2]['effect'][key]=value
            with self.subTest(field=key),self.assertRaises(AssertionError):
                validate_match(CANONICAL,*args)
        args=fixture();args[0]['home_club_key']=False;args[2]['effect']['home_club_key']=False
        with self.assertRaises(AssertionError):validate_match(CANONICAL,*args)

    def test_summary_shapes_bool_minutes_and_action_order_are_rejected(self):
        for mutation in ['effect-key','summary-key','action-key','minute','commentary','order']:
            args=fixture()
            if mutation=='effect-key':args[2]['effect']['unknown']=1
            if mutation=='summary-key':args[3]['frames']=[]
            if mutation=='action-key':args[3]['timeline'][0]['unexpected']=1
            if mutation=='minute':args[3]['timeline'][0]['minute']=True
            if mutation=='commentary':args[3]['timeline'][0]['commentary']='Changed'
            if mutation=='order':args[1]['timeline'].reverse()
            with self.subTest(case=mutation),self.assertRaises(AssertionError):
                validate_match(CANONICAL,*args)


    def test_league_and_wrong_round_are_rejected(self):
        for index,round_number in [(0,5),(-2,4),(-1,3)]:
            args=fixture();canonical=copy.deepcopy(CANONICAL);canonical[6]=index
            args[1]['fixture_index']=index;args[2]['effect']['fixture_index']=index
            args[1]['competition_round']=round_number;args[2]['effect']['competition_round']=round_number
            args[2]['intent_sha256']=digest('career-match:v1',canonical);args[3]['intent_sha256']=args[2]['intent_sha256']
            e=args[2]['effect']
            values=[e[k] for k in ['report_version','fixture_index','fixture_date','competition','competition_round','home_club_key','away_club_key','home_club','away_club','home_goals','away_goals']]
            e['report_identity_sha256']=digest('career-match-report:v1',values+[None,'spatial_v1',e['final_seed'],e['action_count'],e['action_ids_sha256']])
            args[3]['effect']=copy.deepcopy(e)
            with self.subTest(index=index,round=round_number),self.assertRaises(AssertionError):
                validate_match(canonical,*args)

    def test_nested_history_types_reject_bool_int_and_float_aliases(self):
        strict({'history':[{'effect':{'round':4},'rows':[1,True,1.0,None]}]}, {'history':[{'effect':{'round':4},'rows':[1,True,1.0,None]}]})
        for actual,expected in [({'schema_version':True},{'schema_version':1}),([{'result_version':1.0}],[{'result_version':1}]),({'rows':[False]},{'rows':[0]}),({'effect':{'amount':1}},{'effect':{'amount':1.0}}),({'rows':[]},{'rows':[1]}),({'unexpected':1},{'expected':1})]:
            with self.subTest(actual=actual),self.assertRaises(AssertionError):
                strict(actual,expected)

if __name__=='__main__':unittest.main()
