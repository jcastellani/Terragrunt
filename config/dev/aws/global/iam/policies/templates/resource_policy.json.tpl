{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": ${jsonencode(actions)},
      "Effect": "${effect}",
      "Principal": ${jsonencode(principals)},
    }
  ]
}
