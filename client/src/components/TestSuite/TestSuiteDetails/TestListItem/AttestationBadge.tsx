import React, { FC } from 'react';
import { Chip } from '@mui/material';
import PersonIcon from '@mui/icons-material/Person';
import CustomTooltip from '~/components/_common/CustomTooltip';

import useStyles from './styles';

const AttestationBadge: FC = () => {
  const { classes } = useStyles();

  return (
    <CustomTooltip title="The tester will be asked to confirm behavior that Inferno cannot independently verify.">
      <Chip
        icon={<PersonIcon />}
        label="Attestation"
        size="small"
        className={classes.testerVerificationChip}
      />
    </CustomTooltip>
  );
};

export default AttestationBadge;
