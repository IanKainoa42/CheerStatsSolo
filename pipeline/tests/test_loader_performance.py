import unittest
from unittest.mock import MagicMock, patch, ANY
import pandas as pd
from datetime import datetime
from pipeline.loader import Loader
from pipeline.models import Skill, Attempt

class TestLoaderPerformance(unittest.TestCase):
    def setUp(self):
        self.mock_session = MagicMock()
        self.mock_session_factory = MagicMock(return_value=self.mock_session)
        self.loader = Loader(self.mock_session_factory)

    def test_load_data_bulk_skill_creation(self):
        # Create a DataFrame with 3 attempts, 2 new skills, 1 existing skill
        data = [
            # Skill 1 (New)
            {
                'user_id': 'u1', 'name': 'NewSkill1', 'category': 'C1',
                'difficulty': 'Intermediate', 'level': 3,
                'timestamp': datetime(2023, 1, 1, 10, 0, 0),
                'outcome': 'HIT', 'score': 10.0, 'notes': 'n1'
            },
            # Skill 2 (New)
            {
                'user_id': 'u1', 'name': 'NewSkill2', 'category': 'C1',
                'difficulty': 'Intermediate', 'level': 3,
                'timestamp': datetime(2023, 1, 1, 10, 5, 0),
                'outcome': 'MISS', 'score': 0.0, 'notes': 'n2'
            },
            # Skill 1 (New - Repeat)
            {
                'user_id': 'u2', 'name': 'NewSkill1', 'category': 'C1',
                'difficulty': 'Intermediate', 'level': 3,
                'timestamp': datetime(2023, 1, 1, 11, 0, 0),
                'outcome': 'HIT', 'score': 10.0, 'notes': 'n3'
            },
            # Skill 3 (Existing)
            {
                'user_id': 'u1', 'name': 'ExistingSkill', 'category': 'C2',
                'difficulty': 'Advanced', 'level': 6,
                'timestamp': datetime(2023, 1, 1, 12, 0, 0),
                'outcome': 'HIT', 'score': 10.0, 'notes': 'n4'
            }
        ]
        df = pd.DataFrame(data)

        # Mock existing skills query
        # We select (id, name, category) tuples
        # existing_skills = session.execute(stmt).all()
        # Row objects behave like named tuples
        ExistingSkillRow = MagicMock()
        ExistingSkillRow.id = 'exist_id'
        ExistingSkillRow.name = 'ExistingSkill'
        ExistingSkillRow.category = 'C2'

        # Mock existing attempts query (empty result implies all are new attempts)
        # 1st execute: Skills
        # 2nd execute: Attempts

        mock_result_skills = MagicMock()
        mock_result_skills.all.return_value = [ExistingSkillRow]

        mock_result_attempts = MagicMock()
        mock_result_attempts.all.return_value = [] # No existing attempts

        self.mock_session.execute.side_effect = [mock_result_skills, mock_result_attempts]

        # Call load_data
        self.loader.load_data(df)

        # Verification

        # 1. Verify existing skills query was made
        self.assertEqual(self.mock_session.execute.call_count, 2)

        # 2. Verify new skills were added via bulk_insert_mappings
        # We expect 2 new skills (NewSkill1, NewSkill2). NewSkill1 is repeated in data but should be created once.
        self.assertTrue(self.mock_session.bulk_insert_mappings.called)

        # Check calls to bulk_insert_mappings
        # It might be called twice: once for Skills, once for Attempts
        # We can inspect call_args_list

        skill_insert_call = None
        attempt_insert_call = None

        for call in self.mock_session.bulk_insert_mappings.call_args_list:
            args, _ = call
            if args[0] == Skill:
                skill_insert_call = call
            elif args[0] == Attempt:
                attempt_insert_call = call

        self.assertIsNotNone(skill_insert_call, "Skills should be bulk inserted")
        args, _ = skill_insert_call
        new_skills_list = args[1]
        self.assertEqual(len(new_skills_list), 2)

        names = sorted([s['name'] for s in new_skills_list])
        self.assertEqual(names, ['NewSkill1', 'NewSkill2'])

        # 3. Verify flush was called exactly once (to generate IDs for new skills)
        # OPTIMIZATION: Flush is no longer needed as we generate UUIDs manually
        # self.assertEqual(self.mock_session.flush.call_count, 1)

        # 4. Verify bulk save of attempts
        # We expect 4 attempts
        self.assertIsNotNone(attempt_insert_call, "Attempts should be bulk inserted")
        args_attempts, _ = attempt_insert_call
        attempts_list = args_attempts[1]
        self.assertEqual(len(attempts_list), 4)

        # 5. Verify commit
        self.assertTrue(self.mock_session.commit.called)

if __name__ == '__main__':
    unittest.main()
