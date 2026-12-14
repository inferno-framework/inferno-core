import React, { FC } from 'react';
import { Chip } from '@mui/material';
import VisibilityIcon from '@mui/icons-material/Visibility';
import CustomTooltip from '~/components/_common/CustomTooltip';

import useStyles from './styles';

const VisualInspectionBadge: FC = () => {
  const { classes } = useStyles();

  return (
    <CustomTooltip title="The tester will be asked to visually inspect the tested system and confirm behavior that Inferno cannot independently verify.">
      <Chip
        icon={<VisibilityIcon />}
        label="Visual Inspection"
        size="small"
        className={classes.testerVerificationChip}
      />
    </CustomTooltip>
  );
};

export default VisualInspectionBadge;
